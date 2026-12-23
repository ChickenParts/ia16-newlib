#!/usr/bin/env ruby
# Check optional exit providers and the existing raw MZ entry ABI.
require 'digest'
require 'fileutils'
require 'json'
require 'open3'
require 'optparse'
require 'shellwords'

options = { models: %w[tiny small medium compact large], lto: 'full', emulator: 'dosbox' }
OptionParser.new do |p|
  p.banner = 'Usage: run.rb --profile PATH --out DIR [--models LIST] [--lto native|full]'
  p.on('--profile PATH') { |v| options[:profile] = File.expand_path(v) }
  p.on('--out DIR') { |v| options[:out] = File.expand_path(v) }
  p.on('--models LIST') { |v| options[:models] = v.split(',') }
  p.on('--lto MODE', %w[native full]) { |v| options[:lto] = v }
  p.on('--emulator PATH') { |v| options[:emulator] = v }
end.parse!
abort 'Missing profile or output' unless options[:profile] && options[:out]
root = File.expand_path(__dir__)
profile = options.fetch(:profile)
results = {}

options[:models].each do |model|
  abort "Unknown model #{model}" unless %w[tiny small medium compact large].include?(model)
  lane = File.join(options.fetch(:out), model)
  drive = File.join(lane, 'drive')
  FileUtils.mkdir_p(drive)
  cases = {
    'EMPTY' => ['empty.c', '', 0, '', :no_cleanup],
    'CLEAN' => ['cleanup.c', '', 42, 'MBCADL', :atexit],
    'EXPLICIT' => ['cleanup.c', '-DEXPLICIT_EXIT', 42, 'MBCADL', :atexit],
    'DIRECT' => ['cleanup.c', '-DDIRECT_EXIT', 42, 'M', :atexit],
    'RECURSE' => ['cleanup.c', '-DRECURSIVE_EXIT', 43, 'MBAD', :atexit],
    'CTOR' => ['cleanup.c', '-DNO_REGISTRATION', 42, 'MD', :no_cleanup],
    'CTEXIT' => ['cleanup.c', '-DEXIT_IN_CONSTRUCTOR', 42, 'IADL', :atexit],
    'CXA' => ['cxa.c', '', 42, 'ACB', :atexit],
    'CXAALL' => ['cxa.c', '-DFINALIZE_ALL', 42, 'CBAD', :atexit],
    'BUFFER' => ['buffered.c', '', 42, 'BUFFERED', :stdio],
    'BUFDIR' => ['buffered.c', '-DDIRECT_EXIT', 42, '', :stdio]
  }
  cases['RAW'] = ['raw.c', '', 42, 'RAW MZ', :raw] if model == 'small'
  ext = model == 'tiny' ? 'COM' : 'EXE'
  lto = options[:lto] == 'full' ? '-flto' : ''
  script = File.join(File.dirname(profile), 'ia16-pc-msdos/small/lib/dos-clang-small.ld')
  graph = []
  cases.each do |name, (source, defs, _, _, kind)|
    exe = "#{name}.#{ext}"
    if kind == :raw
      command = "ia16_clang_small -nostdlib -fuse-ld=lld -Wl,-m,elf_ia16,--oformat=mz,--gc-sections,--defsym=__stack_size=0x200,-T,#{Shellwords.escape(script)} #{Shellwords.escape(File.join(root, source))} -o #{exe}"
    else
      command = "ia16_clang_#{model} #{lto} #{defs} -ffunction-sections -fdata-sections -c #{Shellwords.escape(File.join(root, source))} -o #{name}.o && ia16_direct_link_#{model} --gc-sections --Map=#{name}.map #{name}.o -o #{exe}"
    end
    graph << "rule build_#{name}\n  command = #{Shellwords.join(['bash', '-e', '-c', ". #{Shellwords.escape(profile)} && #{command}"]).gsub('$', '$$')}\nbuild #{exe}: build_#{name} #{File.join(root, source)} | #{profile}"
  end
  graph << 'build all: phony ' + cases.keys.map { |n| "#{n}.#{ext}" }.join(' ')
  graph << 'default all'
  File.write(File.join(lane, 'build.ninja'), graph.join("\n") + "\n")
  log, status = Open3.capture2e('ninja', '-C', lane)
  File.write(File.join(lane, 'build.log'), log)
  raise "#{model}: build failed: #{log}" unless status.success?
  cases.each do |name, (_, _, _, _, kind)|
    FileUtils.cp(File.join(lane, "#{name}.#{ext}"), drive)
    next if kind == :raw
    map = File.read(File.join(lane, "#{name}.map"))
    atexit_live = map.match?(/\b__call_exitprocs\s*$/)
    stdio_live = map.match?(/libc_stdio_findfp\.o\):\(\.text/) || map.match?(/\b__sinit\s*$/)
    raise "#{model}/#{name}: exit-procedure provider mismatch" unless atexit_live == (kind == :atexit)
    raise "#{model}/#{name}: stdio provider mismatch" unless stdio_live == (kind == :stdio)
    if name == 'EMPTY' && map.include?('libc_stdio_findfp.o')
      raise "#{model}: empty main pulled in stdio storage"
    end
  end
  batch = ['@echo off']
  cases.each do |name, (_, _, code, _, _)|
    batch += ["#{name}.#{ext} > #{name}.TXT", "if errorlevel #{code + 1} goto fail",
              "if not errorlevel #{code} goto fail", "echo OK> #{name}.STA"]
  end
  batch += ['echo DONE> DONE.TXT', 'goto end', ':fail', 'echo FAIL> FAIL.TXT', ':end']
  File.binwrite(File.join(drive, 'RUN.BAT'), batch.join("\r\n") + "\r\n")
  config = <<~CONF
    [sdl]
    fullscreen=false
    output=texture
    texture_renderer=software
    [mouse]
    mouse_capture=nomouse
    mouse_raw_input=false
    [cpu]
    core=normal
    cputype=386
    cycles=max
    [mixer]
    nosound=true
    [autoexec]
    @echo off
    mount c "#{drive}"
    c:
    RUN.BAT
    exit
  CONF
  File.write(File.join(lane, 'dosbox.conf'), config)
  env = { 'SDL_VIDEODRIVER' => 'offscreen', 'SDL_AUDIODRIVER' => 'dummy',
          'XDG_CONFIG_HOME' => File.join(lane, 'config'), 'XDG_DATA_HOME' => File.join(lane, 'data'),
          'XDG_CACHE_HOME' => File.join(lane, 'cache') }
  env.values_at('XDG_CONFIG_HOME', 'XDG_DATA_HOME', 'XDG_CACHE_HOME').each { |p| FileUtils.mkdir_p(p) }
  command = [options.fetch(:emulator), '--noprimaryconf', '--nolocalconf', '--conf', File.join(lane, 'dosbox.conf'), '--exit']
  File.open(File.join(lane, 'dosbox.log'), 'w') do |stream|
    pid = Process.spawn(env, *command, chdir: lane, out: stream, err: [:child, :out], pgroup: true)
    reaped = false
    begin
      File.write(File.join(lane, 'guest-ownership.json'), JSON.pretty_generate(pid: pid, command: command, state: 'running'))
      loop do
        waited, = Process.wait2(pid, Process::WNOHANG)
        if waited
          reaped = true
          break
        end
        if %w[DONE.TXT FAIL.TXT].any? { |f| File.exist?(File.join(drive, f)) }
          begin
            Process.kill('INT', -pid)
          rescue Errno::ESRCH
          end
          Process.wait(pid)
          reaped = true
          break
        end
        sleep 0.25
      end
    ensure
      unless reaped
        begin
          Process.kill('INT', -pid)
          Process.wait(pid)
        rescue Errno::ESRCH, Errno::ECHILD
        end
      end
      File.write(File.join(lane, 'guest-ownership.json'), JSON.pretty_generate(pid: pid, command: command, state: 'reaped'))
    end
  end
  raise "#{model}: DOS guest failed" unless File.exist?(File.join(drive, 'DONE.TXT')) && !File.exist?(File.join(drive, 'FAIL.TXT'))
  results[model] = cases.to_h do |name, (_, _, code, expected, _)|
    actual = File.binread(File.join(drive, "#{name}.TXT")).strip
    raise "#{model}/#{name}: expected #{expected.inspect}, got #{actual.inspect}" unless actual == expected && File.exist?(File.join(drive, "#{name}.STA"))
    exe = File.join(lane, "#{name}.#{ext}")
    [name, { exit: code, output: actual, size: File.size(exe), sha256: Digest::SHA256.file(exe).hexdigest }]
  end
  puts "#{model}: #{cases.size} termination cases passed, empty image #{results[model]['EMPTY'][:size]} bytes"
end
File.write(File.join(options.fetch(:out), 'results.json'), JSON.pretty_generate(results) + "\n")
