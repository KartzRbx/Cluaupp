<< Onde os dados dos jogadores ficam salvos.
!server
!as Store
link "pkg:cluaupp/DataServiceV2.clp" as DataServiceV2
link "../shared/Progress.clp" as Progress
<< O build salva o enum das melhorias, e por isso precisa do link dele aqui.
link "../shared/Remotes.flare" as Remotes

export const DataServiceV2.ProfileStore<Progress.PlayerData> PlayerStore = { Name = "Mina" }
