// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Host OS filesystem and environment adapter isolated from the pure Loader
// logic in `zoneinfo.mbt`.

///|
fn host_read_bytes(file : String) -> Bytes raise Refused {
  if !@fs.path_exists(file) {
    raise Missing(path=file)
  }
  @fs.read_file_to_bytes(file) catch {
    @fs.IOError(said) => raise Unreadable(path=file, said~)
  }
}

///|
fn host_loader() -> Loader {
  Loader::new(read_bytes=host_read_bytes, get_env=key => @env.get_env_var(key))
}
