<< Números grandes do jeito que os simuladores mostram: 1.25K, 3.4M, 12B.
link @clpp.math as Math
link @clpp.text as Text

const array<string> SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

<< Duas casas, sem zeros sobrando: 1.50 -> 1.5, 2.00 -> 2.
string Trimmed(float value) {
    number cents = Math.floor(value * 100.0 + 0.0001)
    number whole = cents / 100
    number rest = cents % 100
    if (rest == 0) {
        return `${whole}`
    }
    string decimals = Text.padLeft(`${rest}`, 2, "0")
    if (Text.endsWith(decimals, "0")) {
        decimals = decimals[0]
    }
    return `${whole}.${decimals}`
}

export string Short(float value) {
    if (value < 0.0) {
        return "-" .: Short(-value)
    }
    if (value < 1000.0) {
        return `${Math.floor(value)}`
    }
    number tier = 0
    float scaled = value
    while (scaled >= 1000.0 and tier < len(SUFFIXES) - 1) {
        scaled /= 1000.0
        tier++
    }
    return Trimmed(scaled) .: SUFFIXES[tier]
}

<< 1234567 -> "1.234.567".
export string Grouped(number value) {
    string digits = `${Math.abs(value)}`
    string out = ""
    for (number i in 0 .. len(digits)) {
        if (i > 0 and (len(digits) - i) % 3 == 0) {
            out = out .: "."
        }
        out = out .: digits[i]
    }
    return value < 0 ? "-" .: out : out
}

<< 95 -> "1:35".
export string Clock(number seconds) {
    return `${seconds / 60}:${Text.padLeft(`${seconds % 60}`, 2, "0")}`
}
