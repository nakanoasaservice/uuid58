import Lean

/-! Print `Spec.lean` as Markdown: its module comments as text and the code
between them, unchanged, as `lean` blocks. Run through `render.sh`. -/
open Lean

private def fenced (code : List String) : List String :=
  let code := (code.dropWhile (·.trimAscii.isEmpty)).reverse.dropWhile (·.trimAscii.isEmpty) |>.reverse
  if code.isEmpty then [] else ["```lean"] ++ code ++ ["```", ""]

def main (args : List String) : IO Unit := do
  let [source] := args | throw (IO.userError "usage: lean --run Render.lean Spec.lean")
  initSearchPath (← findSysroot)
  let env ← importModules #[{ module := `Spec }] {}
  let some comments := getVersoModuleDoc? env `Spec
    | throw (IO.userError "The compiled Spec module was not found.")
  let lines := ((← IO.FS.readFile source).splitOn "\n").toArray
  let mut out := ["<!-- Generated from Spec.lean by render.sh. Do not edit. -->", ""]
  -- Lines are numbered from 1. The code before the first comment is the file header.
  let mut next := 1
  let mut first := true
  for comment in comments do
    let start := comment.declarationRange.pos.line
    let stop := comment.declarationRange.endPos.line
    unless (lines[start - 1]!).startsWith "/-!" && (lines[stop - 1]!).trimAscii.toString == "-/" do
      throw (IO.userError s!"{source}:{start}: put `/-!` and `-/` on lines of their own.")
    unless first do out := out ++ fenced (lines.extract (next - 1) (start - 1)).toList
    let text ← Doc.runMarkdown env (Doc.MarkdownM.run' (Doc.ToMarkdown.toMarkdown comment))
    out := out ++ [text.trimAsciiEnd.toString, ""]
    next := stop + 1
    first := false
  out := out ++ fenced (lines.extract (next - 1) lines.size).toList
  IO.print ("\n".intercalate out)
