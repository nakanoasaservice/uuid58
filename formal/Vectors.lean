import Lean.Data.Json
import UuidTextScan

open Lean Uuid58

private def field (j : Json) (key : String) : Except String String :=
  j.getObjValAs? String key

/-- JSON strings contain Unicode scalar values. JS counts a supplementary scalar as two units. -/
private def utf16 (s : String) : List Js.CodeUnit := s.toList.flatMap fun c =>
  let n := c.toNat
  if n < 0x10000 then [Fin.ofNat _ n] else
    let offset := n - 0x10000
    [Fin.ofNat _ (0xD800 + offset / 1024), Fin.ofNat _ (0xDC00 + offset % 1024)]

/-- The bytes written by a string of hexadecimal digits, two digits to a byte. -/
private def hexBytes (text : String) : Except String (List Byte) := do
  let some ds := parseHex (bytes text) | throw s!"not hexadecimal: {text}"
  let rec pair : List HexDigit → List Byte
    | hi :: lo :: rest => Fin.ofNat _ (hi.val * 16 + lo.val) :: pair rest
    | _ => []
  return pair ds

private def checkPair (uuid encoded : String) (canonical : Bool) : Except String Unit := do
  let .ok w := Js.Text.parse (utf16 uuid) | throw s!"failed to parse {uuid}"
  let v := w.val.uuid w.property
  let .ok value := parseUuid (bytes uuid) | throw s!"specification rejected {uuid}"
  unless value = v do throw s!"wrong specified value for {uuid}"
  if canonical && Js.Text.canonical w.val != utf16 uuid then throw s!"wrong UUID spelling for {encoded}"
  if canonical && formatUuid v != bytes uuid then throw s!"wrong specified spelling for {encoded}"
  if canonical then
    let plain := String.ofList (uuid.toList.filter (· != '-'))
    unless toBytes v = (← hexBytes plain) do throw s!"wrong bytes for {uuid}"
    unless fromBytes (toBytes v) = .ok v do throw s!"bytes of {uuid} do not give its value"
  unless encode v = bytes encoded do throw s!"wrong encoding for {uuid}"
  match decode (bytes encoded) with
  | .ok u => unless u = v do throw s!"wrong value for {encoded}"
  | .error e => throw s!"failed to decode {encoded}: {repr e}"

private def kind : Uuid58.Error → String
  | .invalidLength => "invalid_length"
  | .invalidCharacter => "invalid_character"
  | .overflow => "overflow"

private def checkVectors (json : Json) : Except String Nat := do
  unless (← field json "spec_version") = "1.1.0" do throw "spec version mismatch"
  unless bytes (← field json "alphabet") = alphabet do throw "alphabet mismatch"
  let pairs ← json.getObjValAs? (Array Json) "roundtrip"
  let extra ← (← json.getObjVal? "encode").getObjValAs? (Array Json) "valid"
  let invalidUuid ← (← json.getObjVal? "encode").getObjValAs? (Array Json) "invalid"
  let invalid ← (← json.getObjVal? "decode").getObjValAs? (Array Json) "invalid"
  let invalidBytes ← (← json.getObjVal? "encode").getObjValAs? (Array Json) "invalid_bytes"
  let invalidIntegers ← (← json.getObjVal? "encode").getObjValAs? (Array Json) "invalid_integers"
  for c in pairs do checkPair (← field c "uuid") (← field c "uuid58") true
  for c in extra do checkPair (← field c "input") (← field c "output") false
  for c in invalidUuid do
    let expected ← c.getObjValAs? (Array String) "errors"
    let input ← field c "input"
    let .error e := parseUuid (bytes input) | throw s!"specification accepted {input}"
    unless expected.contains (kind e) do throw s!"wrong specified error for {input}"
    match Js.Text.parse (utf16 input) with
    | .error e => if expected.contains (kind e) then continue
    | .ok _ => pure ()
    throw s!"wrong UUID rejection for {← field c "description"}"
  for c in invalid do
    let expected ← c.getObjValAs? (Array String) "errors"
    match decode (bytes (← field c "input")) with
    | .error e => if expected.contains (kind e) then continue
    | .ok _ => pure ()
    throw s!"wrong rejection for {← field c "description"}"
  for c in invalidBytes do
    let expected ← c.getObjValAs? (Array String) "errors"
    match fromBytes (← hexBytes (← field c "bytes")) with
    | .error e => if expected.contains (kind e) then continue
    | .ok _ => pure ()
    throw s!"wrong rejection for {← field c "description"}"
  for c in invalidIntegers do
    let expected ← c.getObjValAs? (Array String) "errors"
    let text ← field c "integer"
    let some n := text.toInt? | throw s!"not an integer: {text}"
    match fromInt n with
    | .error e => if expected.contains (kind e) then continue
    | .ok _ => pure ()
    throw s!"wrong rejection for {← field c "description"}"
  return pairs.size + extra.size + invalidUuid.size + invalid.size + invalidBytes.size +
    invalidIntegers.size

def main (args : List String) : IO Unit := do
  let [path] := args | throw (IO.userError "expected path to spec/vectors.json")
  let json ← IO.ofExcept (Json.parse (← IO.FS.readFile path))
  IO.println s!"Checked {← IO.ofExcept (checkVectors json)} shared vectors."
