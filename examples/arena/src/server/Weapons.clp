<< Atacar e usar itens: o cliente pede, o servidor decide.
!server
link "../shared/Combat.clp" as Combat
link "../shared/Items.clp" as Items
link "./Enemies.clp" as Enemies
link "./Sessions.clp" as Sessions

const float THROW_RANGE = 60.0

<< Um golpe na frente do personagem.
export void Attack(Sessions.Session session, Vector3 direction, float now) {
    optional<BasePart> root = session.Root()
    if (root == null or not session.IsAlive() or direction.Magnitude < 0.01) {
        return
    }
    match (Sessions.WeaponOf(session).Kind) {
        Items.ItemKind::Weapon(damage, cooldown, range) => {
            guard (session.Cooldowns.Use("attack", now, cooldown)) else {
                return
            }
            Combat.Hit hit = Combat.Hit { Source = session.Name, Damage = damage }
            for (Enemies.Enemy enemy in Enemies.Living()) {
                Vector3 offset = enemy.Root.Position - root.Position
                if (offset.Magnitude <= range and offset.Unit.Dot(direction.Unit) > 0.4) {
                    enemy.TakeDamage(hit)
                    if (session.Weapon == "fire_sword") {
                        enemy.Apply(Combat.Effect::Burn(3), session.Name, now, 2.0)
                    }
                }
            }
        }
        _ => {}
    }
}

void Explode(Sessions.Session session, Vector3 at, number damage, float radius, float now) {
    Explosion blast = Explosion { Position = at, BlastRadius = radius, BlastPressure = 0, DestroyJointRadiusPercent = 0, Parent = Workspace }
    for (Enemies.Enemy enemy in Enemies.Living()) {
        float distance = (enemy.Root.Position - at).Magnitude
        number dealt = Combat.Falloff(damage, distance, radius)
        if (dealt > 0) {
            enemy.TakeDamage(Combat.Hit { Source = session.Name, Damage = dealt })
            enemy.Apply(Combat.Effect::Slow(0.5), session.Name, now, 2.0)
        }
    }
}

<< Usa um item do inventário; `at` é onde a bomba cai.
export void Use(Sessions.Session session, string id, optional<Vector3> at, float now) {
    optional<Items.ItemInfo> info = Items.Find(id)
    if (info == null or not session.IsAlive() or not session.Bag.Has(id, 1)) {
        return
    }
    match (info.Kind) {
        Items.ItemKind::Weapon => session.Weapon = id
        Items.ItemKind::Potion(heal) => {
            if (session.Cooldowns.Use("potion", now, 5.0) and session.Bag.Take(id, 1)) {
                session.Heal(heal)
                session.Refresh()
            }
        }
        Items.ItemKind::Bomb(damage, radius) => {
            optional<BasePart> root = session.Root()
            if (at == null or root == null) {
                return
            }
            if ((at - root.Position).Magnitude <= THROW_RANGE and session.Bag.Take(id, 1)) {
                Explode(session, at, damage, radius, now)
            }
        }
        Items.ItemKind::Material => return
    }
}
