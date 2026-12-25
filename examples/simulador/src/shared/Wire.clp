<< Entre o jogo e o contrato: o .flare tem o próprio enum de melhorias.
link "./Config.clp" as Config
link "./Progress.clp" as Progress
link "./Remotes.flare" as Remotes

export Config.UpgradeKind FromWire(Remotes.Upgrade upgrade) {
    << O `_` no lugar do último: o check da CL++ não vê que os três bastam.
    match (upgrade) {
        Remotes.Upgrade::Power => return Config.UpgradeKind::Power
        Remotes.Upgrade::Luck => return Config.UpgradeKind::Luck
        _ => return Config.UpgradeKind::PetSlots
    }
}

export Remotes.Upgrade ToWire(Config.UpgradeKind kind) {
    match (kind) {
        Config.UpgradeKind::Power => return Remotes.Upgrade::Power
        Config.UpgradeKind::Luck => return Remotes.Upgrade::Luck
        _ => return Remotes.Upgrade::PetSlots
    }
}

export Remotes.Wallet Pack(Progress.Progress progress) {
    array<Remotes.Level> levels = {}
    for (Config.UpgradeKind kind in Config.UPGRADES) {
        push(levels, Remotes.Level { upgrade = ToWire(kind), level = progress.Level(kind) })
    }
    return Remotes.Wallet { coins = progress.Coins, rebirths = progress.Rebirths, levels = levels }
}

export void Unpack(Remotes.Wallet wallet, Progress.Progress progress) {
    progress.Coins = wallet.coins
    progress.Rebirths = wallet.rebirths
    for (Remotes.Level item in wallet.levels) {
        progress.Levels[FromWire(item.upgrade)] = item.level
    }
}
