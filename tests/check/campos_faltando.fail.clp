!server

enum class Rank { Bronze, Silver }

def Weapon {
    string Name = "faca"
}

def Fighter {
    string Name
    Weapon Held
    Rank Level
    Part Body
    func<number, void> OnHit
    << Estes têm um valor inicial, ou podem ser null.
    number Health
    bool IsReady
    array<Weapon> Bag
    dictionary<string, Weapon> Named
    optional<Weapon> Spare
    any Extra
    Weapon Fists = { Name = "punhos" }
}

Part body = Part { }
void Hit(number damage) {
    post(damage)
}

<< Preenchido logo depois também vale.
void Later() {
    Fighter late = { Level = Rank::Bronze, OnHit = Hit }               << expect: falta o campo Body de Fighter
    late.Held = { }
    post(late.Name)
}
Fighter soon = { Level = Rank::Bronze, OnHit = Hit }                   << expect: falta o campo Held de Fighter
soon.Body = body

def Boss:Fighter {
    number Phase = 1
}

Fighter whole = { Name = "Ada", Held = { }, Level = Rank::Bronze, Body = body, OnHit = Hit }
Fighter noWeapon = { Level = Rank::Bronze, Body = body, OnHit = Hit }  << expect: falta o campo Held de Fighter: sem valor, ele seria null. Escreva Held = ..., dê um padrão no def ou use optional<Weapon>
Fighter noRank = Fighter { Held = { }, Body = body, OnHit = Hit }      << expect: falta o campo Level de Fighter
Fighter noBody = { Held = { }, Level = Rank::Silver, OnHit = Hit }     << expect: use optional<Part>
Boss boss = { Held = { }, Level = Rank::Silver, Body = body }          << expect: falta o campo OnHit de Boss: sem valor, ele seria null. Escreva OnHit = ..., dê um padrão no def ou use optional<func<number, void>>
array<Fighter> team = {
    { Held = { }, Body = body, OnHit = Hit }                           << expect: falta o campo Level de Fighter
}
