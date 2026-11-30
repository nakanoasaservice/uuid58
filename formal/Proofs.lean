import Spec

namespace Uuid58

theorem parse_symbol : ∀ (d : Digit), digit? (symbol d) = some d := by decide

set_option maxRecDepth 4096 in
theorem symbol_parse : ∀ (b : Byte), (digit? b).map symbol = some b ∨ digit? b = none := by
  decide

set_option maxRecDepth 8192 in
set_option maxHeartbeats 800000 in
private theorem alphabet_order : ∀ (x y : Digit), symbol x < symbol y ↔ x < y := by
  decide

@[simp] theorem length_digits (k n : Nat) : (digits k n).length = k := by
  induction k generalizing n with
  | zero => rfl
  | succ k ih => simp [digits, ih]

theorem value_lt (ds : List Digit) : value ds < 58 ^ ds.length := by
  induction ds with
  | nil => decide
  | cons d ds ih =>
    have h := Nat.mul_le_mul_right (58 ^ ds.length) (Nat.succ_le_of_lt d.isLt)
    simp only [Nat.succ_mul] at h
    simp only [value, List.length_cons, Nat.pow_succ, Nat.mul_comm (58^ds.length) 58]
    omega

theorem value_digits (k n : Nat) (h : n < 58^k) : value (digits k n) = n := by
  induction k generalizing n with
  | zero => simp_all [digits, value, Nat.lt_one_iff]
  | succ k ih =>
    have p : 0 < 58^k := Nat.pow_pos (by decide)
    have q : n / 58^k < 58 := (Nat.div_lt_iff_lt_mul p).2 (by simpa [Nat.pow_succ, Nat.mul_comm] using h)
    simp only [digits, value, length_digits, Nat.mod_eq_of_lt q, ih _ (Nat.mod_lt _ p)]
    simpa [Nat.mul_comm] using Nat.div_add_mod n (58^k)

theorem digits_value (ds : List Digit) : digits ds.length (value ds) = ds := by
  induction ds with
  | nil => rfl
  | cons d ds ih =>
    have p : 0 < 58 ^ ds.length := Nat.pow_pos (by decide)
    have bound := value_lt ds
    simp [digits, value, Nat.mul_comm d.val, Nat.mul_add_div p,
      Nat.div_eq_of_lt bound, Nat.mod_eq_of_lt bound, Nat.mod_eq_of_lt d.isLt, ih]

theorem parse_map (ds : List Digit) : parse (ds.map symbol) = some ds := by
  induction ds with
  | nil => rfl
  | cons d ds ih => simp [parse, parse_symbol, ih]

theorem map_parse {s : List Byte} {ds : List Digit} (h : parse s = some ds) :
    ds.map symbol = s := by
  induction s generalizing ds with
  | nil => simpa [parse] using h.symm
  | cons b bs ih =>
    cases hd : digit? b with
    | none => simp [parse, hd] at h
    | some d =>
      cases hs : parse bs with
      | none => simp [parse, hd, hs] at h
      | some rest =>
        have hb := symbol_parse b
        simp [hd] at hb
        simp [parse, hd, hs] at h
        subst ds
        simp [hb, ih hs]

theorem parse_append (xs ys : List Byte) :
    parse (xs ++ ys) = (do return (← parse xs) ++ (← parse ys)) := by
  induction xs with
  | nil => simp [parse]
  | cons x xs ih =>
    simp only [List.cons_append, parse, ih]
    cases digit? x <;> cases parse xs <;> cases parse ys <;> rfl

theorem encode_length (v : UUID) : (encode v).length = 22 := by simp [encode]

theorem encode_alphabet (v : UUID) {b : Byte} (h : b ∈ encode v) : b ∈ alphabet := by
  obtain ⟨d, _, rfl⟩ := List.mem_map.mp h
  have hl : alphabet.length = 58 := by decide
  have hd : d.val < alphabet.length := by rw [hl]; exact d.isLt
  rw [symbol, getElem!_pos alphabet d.val hd]
  exact List.getElem_mem _

private theorem fits (v : UUID) : v.val < 58^22 :=
  Nat.lt_trans v.isLt (by decide : 2^128 < 58^22)

theorem decode_encode (v : UUID) : decode (encode v) = .ok v := by
  simp [decode, encode, parse_map, value_digits _ _ (fits v), v.isLt]

theorem encode_decode {s : List Byte} {v : UUID} (h : decode s = .ok v) :
    encode v = s := by
  by_cases hl : s.length = 22
  · cases hp : parse s with
    | none => simp [decode, hl, hp] at h
    | some ds =>
      by_cases hv : value ds < 2^128
      · have eq : (⟨value ds, hv⟩ : UUID) = v := by simpa [decode, hl, hp, hv] using h
        subst v
        have hm := map_parse hp
        have len : ds.length = 22 := by simpa [← hm] using hl
        simpa [encode, ← len, digits_value] using hm
      · simp [decode, hl, hp, hv] at h
  · simp [decode, hl] at h

theorem encode_injective {u v : UUID} (h : encode u = encode v) : u = v := by
  have eq := congrArg decode h
  simpa [decode_encode] using eq

private theorem place_lt {a b x y p : Nat} (hx : x < p) (hy : y < p) :
    a*p + x < b*p + y ↔ a < b ∨ (a = b ∧ x < y) := by
  have step {i j : Nat} (h : i < j) : i*p + p ≤ j*p := by
    simpa [Nat.succ_mul] using Nat.mul_le_mul_right p (Nat.succ_le_of_lt h)
  by_cases h : a < b
  · have := step h; omega
  · by_cases h' : b < a
    · have := step h'; omega
    · have : a = b := by omega
      subst b
      omega

theorem value_order (a b : List Digit) (h : a.length = b.length) :
    a.map symbol < b.map symbol ↔ value a < value b := by
  induction a generalizing b with
  | nil => cases b <;> simp_all [value]
  | cons x xs ih =>
    cases b with
    | nil => simp at h
    | cons y ys =>
      have hl : xs.length = ys.length := by simpa using h
      have inj : symbol x = symbol y ↔ x = y := by
        constructor
        · intro e; have := congrArg digit? e; simpa [parse_symbol] using this
        · exact congrArg symbol
      simp only [List.map_cons, List.cons_lt_cons_iff, alphabet_order, inj, ih ys hl, value, hl]
      simpa only [Fin.lt_def, Fin.ext_iff] using
        (place_lt (a := x.val) (b := y.val) (hl ▸ value_lt xs) (value_lt ys)).symm

/-- `<` on `List Byte` is lexicographic comparison of unsigned bytes. -/
theorem encode_order (u v : UUID) : encode u < encode v ↔ u < v := by
  simpa [encode, Fin.lt_def, value_digits _ _ (fits u), value_digits _ _ (fits v)] using
    value_order (digits 22 u.val) (digits 22 v.val) (by simp)

theorem max_encoding : encode ⟨2^128-1, by decide⟩ = bytes "YcVfxkQb6JRzqk5kF2tNLv" := by decide

/-! The claims of the specification, each proved under the name of its statement. -/

private theorem mem_alphabet_iff (b : Byte) : b ∈ alphabet ↔ (digit? b).isSome := by
  have len : alphabet.length = 58 := by decide
  rw [← List.idxOf_lt_length_iff, len]
  unfold digit?
  by_cases h : alphabet.idxOf b < 58 <;> simp [h]

private theorem parse_isSome (s : List Byte) : (parse s).isSome ↔ ∀ b ∈ s, b ∈ alphabet := by
  induction s with
  | nil => simp [parse]
  | cons b bs ih =>
    rw [List.forall_mem_cons, ← ih, mem_alphabet_iff]
    cases hd : digit? b <;> cases hs : parse bs <;> simp [parse, hd, hs]

set_option maxRecDepth 4096 in
private theorem alphabet_ascii : ∀ a ∈ alphabet, a.val < 128 := by decide

private theorem decode_digits {s : List Byte} {ds : List Digit} (len : s.length = 22)
    (hp : parse s = some ds) :
    decode s = if h : value ds < 2^128 then .ok ⟨value ds, h⟩ else .error .overflow := by
  simp [decode, len, hp]

private theorem overflow_iff {s : List Byte} {ds : List Digit} (len : s.length = 22)
    (hp : parse s = some ds) : decode s = .error .overflow ↔ maxUuid58 < s := by
  have max : (2^128 - 1 : Nat) < 58^22 := by decide
  have shape : ds.length = 22 := by simpa [← map_parse hp] using len
  have order := value_order (digits 22 (2^128 - 1)) ds (by simp [shape])
  rw [value_digits _ _ max, map_parse hp] at order
  have top : (digits 22 (2^128 - 1)).map symbol = maxUuid58 := max_encoding
  rw [top] at order
  rw [order, decode_digits len hp]
  by_cases h : value ds < 2^128 <;> simp [h] <;> omega

theorem encodingShape : EncodingShape :=
  fun v => ⟨encode_length v, fun _ h => encode_alphabet v h⟩

theorem orderPreserved : OrderPreserved := encode_order

theorem roundTrip : RoundTrip := decode_encode

theorem canonical : Canonical := fun _ _ h => encode_decode h

theorem rangeByOrder : RangeByOrder := by
  intro s len letters
  obtain ⟨ds, hp⟩ := Option.isSome_iff_exists.mp ((parse_isSome s).mpr letters)
  exact overflow_iff len hp

theorem decode_nonAscii (s : List Byte) (high : ∃ b ∈ s, 128 ≤ b.val) :
    decode s = .error .invalidLength ∨ decode s = .error .invalidCharacter := by
  obtain ⟨b, mem, high⟩ := high
  by_cases len : s.length = 22
  · right
    cases hp : parse s with
    | none => simp [decode, len, hp]
    | some ds =>
      have := alphabet_ascii b ((parse_isSome s).mp (by simp [hp]) b mem)
      omega
  · left; simp [decode, len]

theorem validByPattern : ValidByPattern := by
  intro s
  by_cases len : s.length = 22
  · cases hp : parse s with
    | none =>
      have bad : ¬ ∀ b ∈ s, b ∈ alphabet := fun all => by simpa [hp] using (parse_isSome s).mpr all
      simp [isValid, decode, len, hp, bad, Except.isOk, Except.toBool]
    | some ds =>
      have letters : ∀ b ∈ s, b ∈ alphabet := (parse_isSome s).mp (by simp [hp])
      have range := overflow_iff len hp
      rw [decode_digits len hp] at range
      have le : s ≤ maxUuid58 ↔ ¬ maxUuid58 < s := List.not_lt.symm
      rw [isValid, decode_digits len hp, le, ← range]
      by_cases h : value ds < 2^128
      · simpa [h, len, Except.isOk, Except.toBool] using letters
      · simp [h, len, Except.isOk, Except.toBool]
  · simp [isValid, decode, len, Except.isOk, Except.toBool]

/-! Section 5: UUID strings. -/

theorem hexValue_lt (ds : List HexDigit) : hexValue ds < 16 ^ ds.length := by
  induction ds with
  | nil => decide
  | cons d ds ih =>
    have h := Nat.mul_le_mul_right (16 ^ ds.length) (Nat.succ_le_of_lt d.isLt)
    simp only [Nat.succ_mul] at h
    simp only [hexValue, List.length_cons, Nat.pow_succ, Nat.mul_comm (16^ds.length) 16]
    omega

@[simp] theorem length_hexDigits (k n : Nat) : (hexDigits k n).length = k := by
  induction k generalizing n with
  | zero => rfl
  | succ k ih => simp [hexDigits, ih]

theorem hexValue_hexDigits (k n : Nat) (h : n < 16^k) : hexValue (hexDigits k n) = n := by
  induction k generalizing n with
  | zero => simp_all [hexDigits, hexValue, Nat.lt_one_iff]
  | succ k ih =>
    have p : 0 < 16^k := Nat.pow_pos (by decide)
    have q : n / 16^k < 16 := (Nat.div_lt_iff_lt_mul p).2 (by simpa [Nat.pow_succ, Nat.mul_comm] using h)
    simp only [hexDigits, hexValue, length_hexDigits, Nat.mod_eq_of_lt q, ih _ (Nat.mod_lt _ p)]
    simpa [Nat.mul_comm] using Nat.div_add_mod n (16^k)

/-- Digit `i` of `k` digits is the coefficient of `16^(k-1-i)`. -/
theorem hexDigits_getElem (k n i : Nat) (h : i < (hexDigits k n).length) :
    (hexDigits k n)[i].val = n / 16^(k-1-i) % 16 := by
  induction k generalizing n i with
  | zero => simp [hexDigits] at h
  | succ k ih =>
    cases i with
    | zero => simp [hexDigits]
    | succ i =>
      have lt : i < k := by simpa [hexDigits] using h
      have split : 16^k = 16^(k-1-i) * (16 * 16^i) := by
        rw [← Nat.pow_succ', ← Nat.pow_add]; congr 1; omega
      simp only [hexDigits, List.getElem_cons_succ, ih, Nat.add_sub_cancel]
      rw [show k - (i + 1) = k - 1 - i by omega, split, Nat.mod_mul_right_div_self,
        Nat.mod_mul_right_mod]

theorem hexDigit_symbol : ∀ d : HexDigit, hexDigit? (hexSymbol d) = some d := by decide

theorem parseHex_symbols (ds : List HexDigit) : parseHex (ds.map hexSymbol) = some ds := by
  induction ds with
  | nil => rfl
  | cons d ds ih => simp [parseHex, hexDigit_symbol, ih]

private theorem parseHex_digits {s : List Byte} {ds : List HexDigit} (h : parseHex s = some ds) :
    ∀ b ∈ s, (hexDigit? b).isSome := by
  induction s generalizing ds with
  | nil => simp
  | cons b bs ih =>
    cases hd : hexDigit? b <;> cases hs : parseHex bs <;> simp_all [parseHex]

/-- A list is the list of its elements, which reduces to a literal when the length is known. -/
theorem explicit {α : Type} [Inhabited α] (s : List α) : s = (List.range s.length).map (s[·]!) := by
  apply List.ext_getElem (by simp)
  intro i h _
  rw [List.getElem_map, List.getElem_range, getElem!_pos s i h]

private theorem hyphenate_shape (f : Nat → Byte) :
    let s := hyphenate ((List.range 32).map f)
    s.length = 36 ∧ hyphenAt.all (fun i => s[i]? = some hyphen) = true ∧
      unhyphenate s = (List.range 32).map f :=
  ⟨rfl, rfl, rfl⟩

private theorem unhyphenate_positions (f : Nat → Byte) :
    unhyphenate ((List.range 36).map f) =
      ((List.range 36).filter (fun i => !hyphenAt.contains i)).map f := rfl

theorem parseUuid_hyphenate (p : List Byte) (len : p.length = 32) :
    parseUuid (hyphenate p) = hexUuid p := by
  obtain ⟨f, rfl⟩ : ∃ f, p = (List.range 32).map f := ⟨_, by have := explicit p; rwa [len] at this⟩
  obtain ⟨size, marks, digits⟩ := hyphenate_shape f
  simp only [parseUuid, size, marks, digits]
  rfl

theorem hexFits : HexFits := fun ds len => by
  have bound := hexValue_lt ds
  rwa [len] at bound

theorem uuidRoundTrip : UuidRoundTrip := by
  intro v
  have fits : v.val < 16^32 := v.isLt
  simp only [formatUuid, parseUuid_hyphenate _ (by simp : ((hexDigits 32 v.val).map hexSymbol).length = 32),
    hexUuid, parseHex_symbols, hexValue_hexDigits _ _ fits]
  exact congrArg Except.ok (Fin.ext (Nat.mod_eq_of_lt v.isLt))

theorem hyphensOptional : HyphensOptional := by
  intro p len
  rw [parseUuid_hyphenate p len]
  simp [parseUuid, len]

set_option maxRecDepth 4096 in
private theorem hex_ascii : ∀ b : Byte, 128 ≤ b.val → hexDigit? b = none := by decide

private theorem hexUuid_rejects {s : List Byte} {b : Byte} (mem : b ∈ s) (bad : hexDigit? b = none) :
    hexUuid s = .error .invalidCharacter := by
  unfold hexUuid
  cases h : parseHex s with
  | none => rfl
  | some ds => simpa [bad] using parseHex_digits h b mem

theorem parseUuid_nonAscii (s : List Byte) (high : ∃ b ∈ s, 128 ≤ b.val) :
    parseUuid s = .error .invalidLength ∨ parseUuid s = .error .invalidCharacter := by
  obtain ⟨b, mem, high⟩ := high
  have bad := hex_ascii b high
  by_cases plain : s.length = 32
  · right; simpa [parseUuid, plain] using hexUuid_rejects mem bad
  · by_cases dashed : s.length = 36
    · right
      rw [parseUuid, ite_eq_right plain, ite_eq_left dashed]
      split
      · next marks =>
        apply hexUuid_rejects _ bad
        obtain ⟨i, hi, at_i⟩ := List.mem_iff_getElem.mp mem
        have digit : ¬ i ∈ hyphenAt := fun at_mark => by
          have := List.all_eq_true.mp marks i at_mark
          simp [List.getElem?_eq_getElem hi, at_i, hyphen, Fin.ext_iff] at this
          omega
        rw [explicit s, dashed, unhyphenate_positions]
        exact List.mem_map.mpr ⟨i, List.mem_filter.mpr ⟨List.mem_range.mpr (dashed ▸ hi),
          by simpa using digit⟩, (getElem!_pos s i hi).trans at_i⟩
      · rfl
    · left; simp [parseUuid, plain, dashed]

/-! Section 4.1: the results allowed for non-ASCII input. -/

theorem not_ascii {s : List Byte} (h : isAscii s = false) : ∃ b ∈ s, 128 ≤ b.val := by
  simpa [isAscii] using h

theorem decodeAllowed : DecodeAllowed := by
  intro s
  unfold Allowed
  split
  · rfl
  · next h => exact decode_nonAscii s (not_ascii (by simpa using h))

theorem parseUuidAllowed : ParseUuidAllowed := by
  intro s
  unfold Allowed
  split
  · rfl
  · next h => exact parseUuid_nonAscii s (not_ascii (by simpa using h))

/-! Section 3.3: values as 16 bytes. -/

theorem bytesValue_lt (bs : List Byte) : bytesValue bs < 256 ^ bs.length := by
  induction bs with
  | nil => decide
  | cons b bs ih =>
    have h := Nat.mul_le_mul_right (256 ^ bs.length) (show b.val + 1 ≤ 256 from b.isLt)
    rw [Nat.add_mul, Nat.one_mul] at h
    simp only [bytesValue, List.length_cons, Nat.pow_succ, Nat.mul_comm (256^bs.length) 256]
    omega

@[simp] theorem length_bytesOf (k n : Nat) : (bytesOf k n).length = k := by
  induction k generalizing n with
  | zero => rfl
  | succ k ih => simp [bytesOf, ih]

theorem bytesValue_bytesOf (k n : Nat) (h : n < 256^k) : bytesValue (bytesOf k n) = n := by
  induction k generalizing n with
  | zero => simp_all [bytesOf, bytesValue, Nat.lt_one_iff]
  | succ k ih =>
    have p : 0 < 256^k := Nat.pow_pos (by decide)
    have q : n / 256^k < 256 := (Nat.div_lt_iff_lt_mul p).2 (by simpa [Nat.pow_succ, Nat.mul_comm] using h)
    simp only [bytesOf, bytesValue, length_bytesOf, Nat.mod_eq_of_lt q, ih _ (Nat.mod_lt _ p)]
    simpa [Nat.mul_comm] using Nat.div_add_mod n (256^k)

theorem bytesOf_bytesValue (bs : List Byte) : bytesOf bs.length (bytesValue bs) = bs := by
  induction bs with
  | nil => rfl
  | cons b bs ih =>
    have p : 0 < 256 ^ bs.length := Nat.pow_pos (by decide)
    have bound := bytesValue_lt bs
    have quotient : (b.val * 256^bs.length + bytesValue bs) / 256^bs.length = b.val := by
      rw [Nat.mul_comm, Nat.mul_add_div p, Nat.div_eq_of_lt bound, Nat.add_zero]
    have rest : (b.val * 256^bs.length + bytesValue bs) % 256^bs.length = bytesValue bs := by
      rw [Nat.mul_comm, Nat.mul_add_mod, Nat.mod_eq_of_lt bound]
    have head : bytesValue (b :: bs) / 256^bs.length % 256 = b.val := by
      rw [bytesValue, quotient]; exact Nat.mod_eq_of_lt b.isLt
    have tail : bytesOf bs.length (bytesValue (b :: bs) % 256^bs.length) = bs := by
      rw [bytesValue, rest, ih]
    exact List.cons_eq_cons.mpr ⟨Fin.ext head, tail⟩

theorem bytesFit : BytesFit := fun bs len => by
  have bound := bytesValue_lt bs
  rwa [len] at bound

theorem bytesRoundTrip : BytesRoundTrip := by
  constructor
  · intro v
    have fits : v.val < 256^16 := v.isLt
    simp only [fromBytes, toBytes, length_bytesOf, ite_true, bytesValue_bytesOf _ _ fits]
    exact congrArg Except.ok (Fin.ext (Nat.mod_eq_of_lt v.isLt))
  · intro bs v ok
    by_cases len : bs.length = 16
    · have value : v.val = bytesValue bs := by
        simp only [fromBytes, len, ite_true, Except.ok.injEq] at ok
        rw [← ok]
        exact Nat.mod_eq_of_lt (bytesFit bs len)
      rw [toBytes, value, ← len, bytesOf_bytesValue]
    · simp [fromBytes, len] at ok

private theorem length_nibbles (bs : List Byte) :
    (bs.flatMap fun b : Byte => [Fin.ofNat 16 (b.val / 16), Fin.ofNat 16 b.val]).length =
      2 * bs.length := by
  induction bs with
  | nil => rfl
  | cons b bs ih =>
    simp only [List.flatMap_cons, List.length_append, List.length_cons, List.length_nil, ih]
    omega

theorem hexIsBytes : HexIsBytes := by
  intro bs
  induction bs with
  | nil => rfl
  | cons b bs ih =>
    have high : b.val / 16 % 16 = b.val / 16 := Nat.mod_eq_of_lt (by have := b.isLt; omega)
    simp only [List.flatMap_cons, List.cons_append, List.nil_append, hexValue, List.length_cons,
      Fin.val_ofNat, length_nibbles, ih, bytesValue, high]
    rw [Nat.pow_succ, Nat.pow_mul]
    have square : (16 : Nat)^2 = 256 := rfl
    rw [square]
    generalize 256 ^ bs.length = p
    have merge : b.val / 16 * (p * 16) + b.val % 16 * p = b.val * p := by
      rw [Nat.mul_comm p 16, ← Nat.mul_assoc, ← Nat.add_mul]
      congr 1; omega
    rw [← Nat.add_assoc, merge]

end Uuid58
