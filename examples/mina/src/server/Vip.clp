<< Se o jogador tem o passe VIP. A pergunta vai à internet e às vezes falha:
<< tenta de novo e, se não der, o jogo segue sem o bônus.
!server
!as Vip
link @roblox.MarketplaceService as MarketplaceService
link "pkg:cluaupp/Promise.clp" as Promise

<< Troque pelo número do passe do seu jogo.
const number VIP_PASS = 1234567
<< Depois da primeira tentativa.
const number RETRIES = 3
const float RETRY_DELAY = 2.0

export Promise.Promise<bool> Check(Player player) {
    return Promise.retryWithDelay(func() -> Promise.Promise<bool> {
        return Promise.try_(func() -> bool {
            return MarketplaceService.UserOwnsGamePassAsync(player.UserId, VIP_PASS)
        })
    }, RETRIES, RETRY_DELAY).catch_(func(Promise.Error reason) -> bool {
        warn(`VIP de ${player.Name}: ${reason.error}`)
        return false
    })
}
