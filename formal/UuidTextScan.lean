import UuidText

/-! Relate a left-to-right parse to the four big-endian words of section 5.1. -/
namespace Uuid58.Js.Text

def isMark (dashed : Bool) (i : Nat) := dashed && marks.contains i

/-- Read the indicated positions, requiring a hyphen at each separator. The natural
accumulator gives the mathematical value of every hex digit, most significant first. -/
def scan (s : List CodeUnit) (dashed : Bool) (positions : List Nat) (acc : Option Nat) : Option Nat :=
  if (positions.filter (isMark dashed)).all (fun i => s[i]!.val == 45) then
    ((positions.filter (fun i => !isMark dashed i)).map (fun i => s[i]!)).foldl step acc
  else none

theorem scan_cons (s : List CodeUnit) (dashed : Bool) (i : Nat) (rest : List Nat) (acc : Option Nat) :
    scan s dashed (i :: rest) acc =
      if isMark dashed i then (if s[i]!.val = 45 then scan s dashed rest acc else none)
      else scan s dashed rest (step acc s[i]!) := by
  cases h : isMark dashed i <;> by_cases hyphen : s[i]!.val = 45 <;>
    simp [scan, h, hyphen, -List.getElem!_eq_getElem?_getD]

private theorem fold_none (s : List CodeUnit) : s.foldl step none = none := by
  induction s with
  | nil => rfl
  | cons u us ih => exact ih

theorem scan_none (s : List CodeUnit) (dashed : Bool) (positions : List Nat) :
    scan s dashed positions none = none := by simp [scan, fold_none]

private theorem fold_from (s : List CodeUnit) (a : Nat) :
    s.foldl step (some a) = (s.foldl step (some 0)).map (fun n => a * 16^s.length + n) := by
  obtain ⟨rev, rfl⟩ : ∃ rev : List CodeUnit, s = rev.reverse :=
    ⟨s.reverse, (List.reverse_reverse _).symm⟩
  induction rev with
  | nil => simp
  | cons u xs ih =>
    simp only [List.reverse_cons, List.foldl_append, List.foldl_cons, List.foldl_nil, List.length_append,
      List.length_singleton, ih]
    cases xs.reverse.foldl step (some 0) <;> cases hd : digit? u <;>
      simp [step, hd, Nat.pow_succ, Nat.add_mul, Nat.mul_assoc, Nat.add_assoc]

def scanResult : Option Nat → Except Error Nat
  | none => .error .invalidCharacter
  | some n => .ok n

private theorem four_blocks (s : List CodeUnit) (dashed : Bool) :
    let b := block s dashed
    let read := fun k => (b k).foldl step (some 0)
    scanResult ((b 0 ++ b 1 ++ b 2 ++ b 3).foldl step (some 0)) =
      (checked (read 0) (read 1) (read 2) (read 3)).map (fun w => w.val.value) := by
  intro b read
  have appendWord (k : Nat) (acc : Option Nat) :
      (b k).foldl step acc = acc.bind (fun a => (read k).map (fun n => a * 2^32 + n)) := by
    cases acc with
    | none => exact fold_none _
    | some a => simpa [b, block, indices, read] using fold_from (b k) a
  have fits (k n : Nat) (h : read k = some n) : n % 2^32 = n :=
    Nat.mod_eq_of_lt (block_fits s dashed k n h)
  simp only [List.foldl_append]
  rw [appendWord 3, appendWord 2, appendWord 1]
  change scanResult ((((read 0).bind _).bind _).bind _) = _
  cases h0 : read 0 <;> cases h1 : read 1 <;> cases h2 : read 2 <;> cases h3 : read 3 <;>
    simp [checked, Except.map, scanResult, Words.value]
  rw [fits 0 _ h0, fits 1 _ h1, fits 2 _ h2, fits 3 _ h3]

theorem scan_spec (s : List CodeUnit) (dashed : Bool) (len : s.length = if dashed then 36 else 32) :
    scanResult (scan s dashed (List.range' 0 s.length) (some 0)) =
      (parse s).map (fun w => w.val.value) := by
  have separators : ∀ d : Bool,
      (List.range' 0 (if d then 36 else 32)).filter (isMark d) = (if d then marks else []) := by decide
  have digits : ∀ d : Bool,
      (List.range' 0 (if d then 36 else 32)).filter (fun i => !isMark d i) =
        indices d 0 ++ indices d 1 ++ indices d 2 ++ indices d 3 := by decide
  have shape : form 32 36 s.length = some dashed := by rw [len]; cases dashed <;> rfl
  unfold parse
  rw [shape]
  simp only [scan, len, separators, digits, List.map_append]
  cases dashed with
  | false => exact four_blocks s false
  | true =>
    change scanResult (if hasMarks s then _ else none) = _
    cases hasMarks s <;> first | rfl | exact four_blocks s true

end Uuid58.Js.Text

namespace Uuid58

/-- Section 5.1 on byte slices. Widen each byte separately to preserve byte-length errors. -/
def parseUuidBytes (bs : List Byte) : Except Error UUID :=
  (Js.Text.parse (bs.map Js.toCodeUnit)).map fun w => w.val.uuid w.property

end Uuid58

/-! Section 5.1 of the specification, which is defined on bytes, agrees with this model. -/
namespace Uuid58.Js.Text

private theorem hex_invalid : hexDigit? ⟨128, by decide⟩ = none := by decide

set_option maxRecDepth 8192 in
private theorem digit_byte : ∀ b : Byte, digit? (toCodeUnit b) = hexDigit? b := by decide

theorem digit_specByte (u : CodeUnit) : digit? u = hexDigit? (specByte u) := by
  by_cases h : u.val < 128
  · have eq : toCodeUnit (specByte u) = u := by apply Fin.ext; simp [specByte, h, toCodeUnit]
    rw [← digit_byte, eq]
  · have none : digit? u = none := by
      unfold digit?
      split <;> first | omega | (split <;> first | omega | (split <;> first | omega | rfl))
    have bad : specByte u = ⟨128, by decide⟩ := by simp [specByte, h]
    rw [none, bad]
    exact hex_invalid.symm

private theorem fold_hex (us : List CodeUnit) (a : Nat) :
    us.foldl step (some a) =
      (parseHex (us.map specByte)).map fun ds => a * 16^ds.length + hexValue ds := by
  induction us generalizing a with
  | nil => simp [parseHex, hexValue]
  | cons u us ih =>
    simp only [List.foldl_cons, List.map_cons, parseHex, step, ← digit_specByte]
    cases digit? u with
    | none => simpa using fold_none us
    | some d =>
      change List.foldl step (some (a * 16 + d.val)) us = _
      rw [ih]
      cases parseHex (us.map specByte) with
      | none => rfl
      | some ds =>
        change some ((a * 16 + d.val) * 16^ds.length + hexValue ds) =
          some (a * 16^(ds.length + 1) + (d.val * 16^ds.length + hexValue ds))
        rw [Nat.pow_succ, Nat.add_mul, Nat.mul_assoc, Nat.mul_comm 16, Nat.add_assoc]

private theorem hexUuid_fold (us : List CodeUnit) :
    hexUuid (us.map specByte) = (scanResult (us.foldl step (some 0))).map (Fin.ofNat _) := by
  rw [fold_hex, hexUuid]
  cases parseHex (us.map specByte) <;> simp [scanResult, Except.map]

private theorem mark_specByte (u : CodeUnit) : (u.val == 45) = decide (specByte u = hyphen) := by
  have mark : (hyphen : Byte).val = 45 := rfl
  by_cases h : u.val < 128
  · have same : (specByte u).val = u.val := by simp [specByte, h]
    by_cases e : u.val = 45 <;> simp [Fin.ext_iff, same, mark, e]
  · have high : (specByte u).val = 128 := by unfold specByte; rw [dite_eq_right h]
    have other : u.val ≠ 45 := by omega
    simp [Fin.ext_iff, high, mark, other]

private theorem plain_blocks (f : Nat → CodeUnit) :
    let s := (List.range 32).map f
    block s false 0 ++ block s false 1 ++ block s false 2 ++ block s false 3 = s := rfl

private theorem dashed_blocks (f : Nat → CodeUnit) :
    let s := (List.range 36).map f
    (block s true 0 ++ block s true 1 ++ block s true 2 ++ block s true 3).map specByte =
      unhyphenate (s.map specByte) := rfl

private theorem dashed_marks (f : Nat → CodeUnit) :
    let s := (List.range 36).map f
    hyphenAt.all (fun i => (s.map specByte)[i]? = some hyphen) = hasMarks s := by
  intro s
  change (decide (some (specByte (f 8)) = some hyphen) && (decide (some (specByte (f 13)) = some hyphen) &&
    (decide (some (specByte (f 18)) = some hyphen) && (decide (some (specByte (f 23)) = some hyphen) && true)))) =
    ((f 8).val == 45 && ((f 13).val == 45 && ((f 18).val == 45 && ((f 23).val == 45 && true))))
  simp only [mark_specByte, Option.some.injEq]

/-- The parser of this model returns the value that the specification assigns to the same text. -/
theorem parse_spec (s : List CodeUnit) :
    (parse s).map (fun w => w.val.uuid w.property) = parseUuid (s.map specByte) := by
  have value (r : Except Error ValidWords) : r.map (fun w => w.val.uuid w.property) =
      (r.map fun w => w.val.value).map (Fin.ofNat _) := by
    cases r with
    | error e => rfl
    | ok w => exact congrArg Except.ok (Fin.ext (Nat.mod_eq_of_lt (w.val.uuid w.property).isLt).symm)
  have fold (dashed : Bool) (shape : form 32 36 s.length = some dashed) :
      (parse s).map (fun w => w.val.uuid w.property) =
        if dashed && !hasMarks s then .error .invalidCharacter
        else hexUuid ((block s dashed 0 ++ block s dashed 1 ++ block s dashed 2 ++ block s dashed 3).map specByte) := by
    rw [hexUuid_fold, value]
    unfold parse
    rw [shape]
    dsimp only
    cases dashed && !hasMarks s
    · exact congrArg (Except.map (Fin.ofNat _)) (four_blocks s dashed).symm
    · rfl
  by_cases plain : s.length = 32
  · obtain ⟨f, rfl⟩ : ∃ f, s = (List.range 32).map f := ⟨_, by have := explicit s; rwa [plain] at this⟩
    rw [fold false rfl, plain_blocks f]
    rfl
  · by_cases dashed : s.length = 36
    · obtain ⟨f, rfl⟩ : ∃ f, s = (List.range 36).map f := ⟨_, by have := explicit s; rwa [dashed] at this⟩
      rw [fold true rfl, dashed_blocks f, parseUuid, dashed_marks f]
      cases hasMarks ((List.range 36).map f) <;> rfl
    · have shape : form 32 36 s.length = none := by simp [form, plain, dashed]
      simp [parse, shape, parseUuid, plain, dashed, Except.map]

/-! Section 5.2 of the specification agrees with the canonical text of this model. -/

private theorem lower_symbol : ∀ d : Nibble, toCodeUnit (hexSymbol d) = lower d := by decide

private theorem hyphenate_layout (g : Nat → Byte) :
    hyphenate ((List.range 32).map g) = (List.range 36).map (fun p =>
      match digitIndex p with
      | none => hyphen
      | some j => g j) := rfl

private theorem nibble_spec (n j : Nat) (hj : j < 32) :
    n / 16^(31 - j) % 16 = (nibble (word (Words.ofNat n) (j/8)) (j%8)).val := by
  change _ = (nibble (word ⟨n/2^32/2^32/2^32, n/2^32/2^32%2^32, n/2^32%2^32, n%2^32⟩ (j/8)) (j%8)).val
  iterate 32
    cases j
    case zero =>
      first
      | solve | simp [nibble, word]
      | simp [nibble, word]; omega
    rename_i j
  omega

/-- The canonical text of this model is the form that the specification produces. -/
theorem canonical_spec (v : UUID) :
    canonical (Words.ofNat v.val) = (formatUuid v).map toCodeUnit := by
  let p := (hexDigits 32 v.val).map hexSymbol
  have size : p.length = 32 := by simp [p]
  have enumerate : p = (List.range 32).map (p[·]!) := by have := explicit p; rwa [size] at this
  change _ = (hyphenate p).map toCodeUnit
  rw [enumerate, hyphenate_layout]
  simp only [canonical, List.map_map]
  apply List.map_congr_left
  intro q hq
  have bound : ∀ q : Fin 36, (digitIndex q.val).getD 0 < 32 := by decide
  have hj := bound ⟨q, List.mem_range.mp hq⟩
  simp only [Function.comp_apply, character]
  cases h : digitIndex q with
  | none => rfl
  | some j =>
    have lt : j < 32 := by simpa [h] using hj
    have at_j : p[j]! = hexSymbol ((hexDigits 32 v.val)[j]'(by simpa using lt)) := by
      rw [getElem!_pos p j (by omega)]; simp [p]
    simp only [at_j, lower_symbol]
    exact congrArg lower (Fin.ext ((nibble_spec v.val j lt).symm.trans
      (hexDigits_getElem 32 v.val j (by simpa using lt)).symm))

end Uuid58.Js.Text

namespace Uuid58

private theorem parseHex_map (g : Byte → Byte) (hex : ∀ b, hexDigit? (g b) = hexDigit? b)
    (s : List Byte) : parseHex (s.map g) = parseHex s := by
  induction s with
  | nil => rfl
  | cons b bs ih => simp only [List.map_cons, parseHex, hex, ih]

/-- Parsing depends only on which characters are hyphens and which hexadecimal digit each one writes. -/
private theorem parseUuid_map (g : Byte → Byte) (hex : ∀ b, hexDigit? (g b) = hexDigit? b)
    (mark : ∀ b, g b = hyphen ↔ b = hyphen) (s : List Byte) : parseUuid (s.map g) = parseUuid s := by
  have marks : hyphenAt.all (fun i => (s.map g)[i]? = some hyphen) =
      hyphenAt.all (fun i => s[i]? = some hyphen) := by
    congr 1; funext i
    rw [List.getElem?_map]
    cases s[i]? <;> simp [mark]
  have digits : unhyphenate (s.map g) = (unhyphenate s).map g := by
    simp [unhyphenate, List.map_take, List.map_drop]
  simp only [parseUuid, List.length_map, marks, digits, hexUuid, parseHex_map g hex]

set_option maxRecDepth 8192 in
private theorem widen_hex : ∀ b : Byte, hexDigit? (Js.specByte (Js.toCodeUnit b)) = hexDigit? b := by
  decide

set_option maxRecDepth 8192 in
private theorem widen_mark : ∀ b : Byte, Js.specByte (Js.toCodeUnit b) = hyphen ↔ b = hyphen := by
  decide

/-- On bytes, this model is the parser of the specification. -/
theorem parseUuidBytes_spec (bs : List Byte) : parseUuidBytes bs = parseUuid bs := by
  rw [parseUuidBytes, Js.Text.parse_spec, List.map_map]
  exact parseUuid_map _ widen_hex widen_mark bs

end Uuid58
