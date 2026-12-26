// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
pub using @moondate {parse_layout, type CompiledLayout}

///|
/// Precompile a Go reference-time layout for repeated formatting and parsing.
pub fn compile_layout(layout : StringView) -> CompiledLayout {
  @moondate.CompiledLayout::compile(layout)
}

///|
/// Format `moment` using a Go reference-time `layout`.
pub fn layout(moment : @moondate.Moment, layout : StringView) -> String {
  moment.layout(layout)
}
