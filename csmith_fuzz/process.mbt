///|
async fn ensure_dir(path : String) -> Unit {
  if !@fs.exists(path) {
    @fs.mkdir(path, recursive=true)
  }
}

///|
fn[T : ToJson + FromJson] stringify_report(value : T) -> String {
  let json = Json(value)
  let _roundtrip : T = @json.from_json(json) catch { _ => value }
  json.stringify(indent=2)
}

///|
async fn[T : ToJson + FromJson] write_json_file(
  path : String,
  value : T,
) -> Unit {
  @fs.write_text(path, stringify_report(value) + "\n")
}

///|
fn tmp_root() -> String {
  match @env.get_env_var("TMPDIR") {
    Some(dir) if dir != "" => dir
    _ => "/tmp"
  }
}

///|
async fn run_command_checked_timed(
  cmd : CommandLine,
  timeout_seconds : Int32,
  context : String,
  cwd? : String,
) -> Unit {
  let rc = run_command_with_timeout(cmd, timeout_seconds, cwd?)
  if rc != 0 {
    raise CommandFailed(context, rc)
  }
}

///|
async fn run_command_with_timeout(
  cmd : CommandLine,
  timeout_seconds : Int32,
  cwd? : String,
) -> Int32 {
  match
    @async.with_timeout_opt(timeout_seconds * 1000, () => {
      match cwd {
        Some(dir) => @process.run(cmd.program, cmd.args, cwd=dir).exit_code
        None => @process.run(cmd.program, cmd.args).exit_code
      }
    }) {
    Some(rc) => rc
    None => 124
  }
}

///|
async fn run_command_capture(
  cmd : CommandLine,
  timeout_seconds : Int32,
  cwd? : String,
) -> CommandResult {
  match
    @async.with_timeout_opt(timeout_seconds * 1000, () => {
      match cwd {
        Some(dir) =>
          @process.run(
            cmd.program,
            cmd.args,
            cwd=dir,
            stdout=Collect,
            stderr=DuplicateStdout,
          )
        None =>
          @process.run(
            cmd.program,
            cmd.args,
            stdout=Collect,
            stderr=DuplicateStdout,
          )
      }
    }) {
    Some(res) =>
      {
        code: res.exit_code,
        timed_out: timed_out(res.exit_code),
        output: res.stdout_text(),
      }
    None =>
      {
        code: 124,
        timed_out: true,
        output: "timed out after \{timeout_seconds} seconds\n",
      }
  }
}

///|
fn source_id(source : String) -> String {
  let mut h = 0
  for ch in source {
    h = h * 31 + ch.to_int()
  }
  h.to_string()
}

///|
fn temp_file_path(prefix : String, seed : String, suffix : String) -> String {
  @path.Path::join(tmp_root(), "csmith_\{prefix}_\{source_id(seed)}\{suffix}").to_string()
}
