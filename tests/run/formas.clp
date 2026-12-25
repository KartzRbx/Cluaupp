<< O Luau mais curto (for k, v; lambda sem cópia; >= no lugar de not <) tem de
<< fazer o mesmo que a CL++.
array<number> a = { 1, 2, 3 }
for (number x in a) { if (x < 3) { push(a, x * 10) } }
post(a)
array<number> out = {}
for (number x in a) { push(out, x) }
post(len(out))
dictionary<string, number> stock = { a = 1, b = 2 }
number sum = 0
for (string k in stock) { number v = stock[k]
  v += 1
  sum += v }
post(sum .: " " .: stock["a"])
for (string k in stock) { number v = stock[k]
  stock[k] = v * 10
  sum += v + stock[k] }
post(sum)
remove(stock, "a")
post(find(stock, "a") .: " " .: (not find(stock, "b")))
void Counter() {
    number c = 0
    func<number> next = func() -> number { c += 1
      return c }
    post(next() .: next())
    number d = 0
    func<number> other = func() -> number { d += 1
      return d }
    post(other() .: other() .: d)
    array<func<number>> many = {}
    number e = 0
    for (number i in 0 .. 2) { push(many, func() -> number { e += 1
      return e }) }
    post(many[0]() .: many[0]() .: many[1]())
    for (number i in 0 .. 2) { number f = i * 10
      push(many, func() -> number { f += 1
      return f }) }
    post(many[2]() .: " " .: many[3]() .: " " .: many[2]())
}
Counter()
number Pick(number n) {
    match (n * 2) { 2 => return 1
      4 => post("quatro")
      _ => {} }
    match (n + 1) { 3 => { match (n + 5) { 7 => post("sete")
         _ => {} } }
      _ => post("outro") }
    return 0 }
post(Pick(1) .: Pick(2) .: Pick(3))
float nan = 0.0 / 0.0
if (not (nan >= 1.0)) { post("nan") }
number i = 5
if (not (i >= 5)) { post("errado") }
bool both = not (i < 5) and not (i > 5)
post(both)
for (number k in 3 .. 9) { post(k / 3 .: k % 3) }
for (number k in 3 .. 5) { k -= 5
  post(k / 3 .: k % 3) }
const number STEP = 4
for (number k in 0 .. 2) { post((k + 5) / STEP .: (k - 5) / STEP) }
pop(a)
remove(a, 0)
post(a)
