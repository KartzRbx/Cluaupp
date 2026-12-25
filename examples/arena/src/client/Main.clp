<< O mínimo do cliente: mostra o que o servidor conta e manda o clique.
!client
link @roblox.Players as Players
link @roblox.UserInputService as Input
link "../shared/Remotes.flare" as Remotes

Player me = Players.LocalPlayer

Remotes.RoundChanged.Connect(func(Remotes.RoundChanged round) {
    post(round.text)
})
Remotes.Feed.Connect(func(Remotes.Feed feed) {
    post(feed.text)
})
Remotes.BagChanged.Connect(func(Remotes.BagChanged bag) {
    for (Remotes.SlotView slot in bag.slots) {
        post(`${slot.item} x${slot.count}`)
    }
})
Remotes.Damaged.Connect(func(Remotes.Damaged damaged) {
    post(`${damaged.target.Name} levou ${damaged.amount}`)
})

Input.InputBegan.Connect(func(InputObject input, bool typing) {
    if (typing) {
        return
    }
    if (input.UserInputType == Enum.UserInputType::MouseButton1) {
        optional<Model> character = me.Character
        if (character != null) {
            Remotes.Attack.Fire(Remotes.Attack { direction = character.GetPivot().LookVector })
        }
    } else if (input.KeyCode == Enum.KeyCode::Q) {
        Remotes.UseItem.Fire(Remotes.UseItem { item = "potion" })
    } else if (input.KeyCode == Enum.KeyCode::B) {
        post(Remotes.Buy.Invoke(Remotes.Buy { item = "potion", amount = 1 }))
    }
})
