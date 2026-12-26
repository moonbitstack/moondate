// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
pub using @moondate {type CompiledPattern}

///|
/// Precompile a Unicode UTS #35 LDML pattern for repeated formatting and parsing.
pub fn compile_pattern(pattern : StringView) -> CompiledPattern {
  @moondate.CompiledPattern::compile(pattern)
}
