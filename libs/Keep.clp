<<[ Os dados de cada jogador: carrega quando ele entra, salva de tempos em
    tempos e salva de novo quando ele sai ou o servidor fecha.

    Só um servidor abre os dados de um jogador por vez (a trava), e nada que
    não foi lido direito é escrito por cima do que estava salvo.
]>>
!server
!as Keep

link @clpp.time as Time
link @roblox.DataStoreService as DataStoreService
link @roblox.HttpService as HttpService
link @roblox.Players as Players
link @roblox.task as Task
link "./Schema.clp" as Schema
link "./Spark.clp" as Spark

<< Quantas vezes pedir os dados. Na última, a trava de outro servidor é
<< ignorada: depois de uns 40 segundos ele não vai mais responder.
const number ATTEMPTS = 8
const number SAVE_ATTEMPTS = 4

export def Profile<T> {
    << Mude os campos direto: `profile.Data.Coins += 5`.
    T Data
    Player Owner
    Store<T> Store
    string Key
    << Quem tem a trava é esta abertura, não o servidor: um jogador que sai e
    << volta para o mesmo servidor também espera o último salvamento.
    string Id
    << Falso depois que os dados foram fechados: o que mudar não é mais salvo.
    bool IsActive = true

    << Salva agora. Falso quando não deu.
    bool Save() {
        return @IsActive and @Store.Write(@this, false)
    }

    << Salva e solta a trava. O Keep já chama quando o jogador sai.
    void Close() {
        if (@IsActive) {
            @Store.Leaving.Fire(@this)
            @IsActive = false
            @Store.Write(@this, true)
            @Store.Forget(@this)
        }
    }
}

<< O que uma chamada ao DataStore descobriu.
def Attempt {
    bool IsDone
    << Outro servidor está com os dados.
    bool IsBusy
    << Por que não dá para usar o que está salvo.
    string Problem
    number Version
    any Data
}

export def Store<T> {
    << O nome do DataStore. Trocar o nome começa tudo do zero.
    string Name
    string Prefix = "Player_"
    << Segundos entre um salvamento e outro.
    number SaveEvery = 300
    << Guarda só na memória do servidor, para testar no Studio sem DataStore.
    bool IsMock
    string KickText = "Não deu para carregar seus dados. Entre de novo em um minuto."
    << Mudanças no formato, uma função por versão, sempre no fim da lista. Cada
    << uma recebe a tabela salva e devolve a tabela no formato seguinte.
    array<func<any, any>> Steps
    << Os dados de um jogador ficaram prontos.
    Spark.Signal<Profile<T>> Loaded = {}
    << Última chance de mudar os dados antes de salvar e fechar.
    Spark.Signal<Profile<T>> Leaving = {}
    << O Cluaupp preenche.
    Schema.Schema<T> Schema
    dictionary<number, Profile<T>> Profiles = {}
    << Quantos ainda estão sendo salvos: o servidor espera por eles.
    number Writing
    dictionary<string, any> Memory = {}
    optional<DataStore> Source = null
    bool IsStarted

    << Começa a cuidar de quem está no jogo e de quem entrar. Conecte o
    << Loaded antes.
    void Start() {
        guard (not @IsStarted) else {
            return
        }
        if (@Name == "") {
            report("Keep: o Store precisa de um Name")
        }
        @IsStarted = true
        if (not @IsMock) {
            @Source = DataStoreService.GetDataStore(@Name)
        }
        Players.PlayerAdded.Connect(func(Player player) {
            @Open(player)
        })
        Players.PlayerRemoving.Connect(func(Player player) {
            optional<Profile<T>> profile = @Get(player)
            if (profile != null) {
                profile.Close()
            }
        })
        Game.BindToClose(func() {
            @CloseAll()
        })
        for (Player player in Players.GetPlayers()) {
            Task.spawn(func() {
                @Open(player)
            })
        }
    }

    << Os dados de um jogador, ou null se ainda não chegaram.
    optional<Profile<T>> Get(Player player) {
        if (find(@Profiles, player.UserId)) {
            return @Profiles[player.UserId]
        }
        return null
    }

    << Espera os dados chegarem; null se o jogador sair antes.
    optional<Profile<T>> Wait(Player player) {
        while (@IsHere(player)) {
            optional<Profile<T>> profile = @Get(player)
            if (profile != null) {
                return profile
            }
            Task.wait(0.1)
        }
        return null
    }

    bool IsHere(Player player) {
        return player.Parent != null
    }

    << O UpdateAsync, ou a memória no IsMock.
    void Update(string key, func<any, any> change) {
        optional<DataStore> source = @Source
        if (source != null) {
            source.UpdateAsync(key, change)
            return
        }
        any old = null
        if (find(@Memory, key)) {
            old = @Memory[key]
        }
        any made = change(old)
        if (made != null) {
            @Memory[key] = made
        }
    }

    << Pega a trava e lê o que está salvo.
    Attempt Claim(string key, string id, bool isForced) {
        Attempt attempt = Attempt {}
        @Update(key, func(any old) -> any {
            << O Roblox pode chamar esta função de novo: ela recomeça do zero.
            attempt.IsDone = false
            attempt.IsBusy = false
            attempt.Problem = ""
            attempt.Data = null
            attempt.Version = len(@Steps)
            any record = old
            if (record == null) {
                dictionary<string, any> fresh = {}
                record = fresh
            } else if (not record:is<dictionary>) {
                attempt.Problem = "não foi salvo pelo Keep"
                return null
            } else if (record["Version"] == null) {
                attempt.Problem = "não foi salvo pelo Keep"
                return null
            } else {
                attempt.Data = record["Data"]
                attempt.Version = record["Version"]
            }
            if (attempt.Version > len(@Steps)) {
                attempt.Problem = "foi salvo por uma versão mais nova do jogo"
                return null
            }
            any lock = record["Lock"]
            if (lock != null and not isForced) {
                float age = Time.now() - lock["At"]
                if (lock["Id"] != id and age < @SaveEvery * 3) {
                    attempt.IsBusy = true
                    return null
                }
            }
            if (record["Version"] == null) {
                record["Version"] = len(@Steps)
            }
            record["Lock"] = { Id = id, At = Time.now() }
            attempt.IsDone = true
            return record
        })
        return attempt
    }

    void Open(Player player) {
        string key = @Prefix .: player.UserId
        string id = HttpService.GenerateGUID(false)
        string problem = "outro servidor não soltou os dados"
        for (number turn in 1 .. ATTEMPTS + 1) {
            guard (@IsHere(player)) else {
                return
            }
            optional<Attempt> attempt = null
            try {
                attempt = @Claim(key, id, turn == ATTEMPTS)
            } catch (reason) {
                problem = reason
            }
            if (attempt != null) {
                if (attempt.Problem != "") {
                    problem = attempt.Problem
                    break
                }
                if (attempt.IsDone) {
                    problem = @Finish(player, key, id, attempt)
                    if (problem == "") {
                        return
                    }
                    break
                }
            }
            Task.wait(Clamp(turn * 2, 8))
        }
        warn("Keep: " .: key .: ": " .: problem)
        if (@IsHere(player)) {
            player.Kick(@KickText)
        }
    }

    << Transforma o que foi lido num Profile. "" quando deu certo.
    string Finish(Player player, string key, string id, Attempt attempt) {
        string problem = ""
        optional<Profile<T>> made = null
        try {
            T data = @Schema.New()
            any saved = attempt.Data
            if (saved != null) {
                for (number step in attempt.Version .. len(@Steps)) {
                    saved = @Steps[step](saved)
                }
                data = @Schema.Load(saved)
            }
            made = Profile<T> { Data = data, Owner = player, Store = @this, Key = key, Id = id }
        } catch (reason) {
            problem = reason
        }
        if (made == null) {
            << O que está salvo fica como está: só a trava sai.
            @Release(key, id)
            return problem
        }
        if (not @IsHere(player)) {
            @Release(key, id)
            return ""
        }
        @Profiles[player.UserId] = made
        @KeepSaving(made)
        @Loaded.Fire(made)
        return ""
    }

    void KeepSaving(Profile<T> profile) {
        Task.spawn(func() {
            while (profile.IsActive) {
                Task.wait(@SaveEvery)
                profile.Save()
            }
        })
    }

    void Release(string key, string id) {
        try {
            @Update(key, func(any old) -> any {
                if (not Holds(old, id)) {
                    return null
                }
                any record = old
                record["Lock"] = null
                return record
            })
        } catch (reason) {
            warn("Keep: " .: key .: ": " .: reason)
        }
    }

    << Grava os dados e renova (ou solta) a trava.
    bool Write(Profile<T> profile, bool isLast) {
        any saved = null
        try {
            saved = @Schema.Save(profile.Data)
        } catch (reason) {
            << Um valor que não dá para salvar: fica o último que deu certo.
            warn("Keep: " .: profile.Key .: ": " .: reason)
            if (isLast) {
                @Release(profile.Key, profile.Id)
            }
            return false
        }
        @Writing += 1
        Attempt attempt = Attempt {}
        for (number turn in 1 .. SAVE_ATTEMPTS + 1) {
            try {
                @Update(profile.Key, func(any old) -> any {
                    attempt.IsBusy = not Holds(old, profile.Id)
                    if (attempt.IsBusy) {
                        return null
                    }
                    any record = old
                    record["Data"] = saved
                    record["Version"] = len(@Steps)
                    if (isLast) {
                        record["Lock"] = null
                    } else {
                        record["Lock"] = { Id = profile.Id, At = Time.now() }
                    }
                    return record
                })
                attempt.IsDone = not attempt.IsBusy
                break
            } catch (reason) {
                warn("Keep: " .: profile.Key .: ": " .: reason)
                if (turn < SAVE_ATTEMPTS) {
                    Task.wait(turn)
                }
            }
        }
        @Writing -= 1
        if (attempt.IsBusy and profile.IsActive) {
            << Outro servidor abriu os dados: salvar daqui apagaria o de lá.
            profile.IsActive = false
            @Forget(profile)
            profile.Owner.Kick(@KickText)
        }
        return attempt.IsDone
    }

    void Forget(Profile<T> profile) {
        number id = profile.Owner.UserId
        if (find(@Profiles, id)) {
            if (@Profiles[id].Id == profile.Id) {
                remove(@Profiles, id)
            }
        }
    }

    << O servidor vai fechar: salva todos ao mesmo tempo e espera.
    void CloseAll() {
        array<Profile<T>> open = {}
        for (number id in @Profiles) {
            push(open, @Profiles[id])
        }
        for (Profile<T> profile in open) {
            Task.spawn(func() {
                profile.Close()
            })
        }
        while (@Writing > 0) {
            Task.wait()
        }
    }
}

bool Holds(any record, string id) {
    if (record == null) {
        return false
    }
    any lock = record["Lock"]
    return lock != null and lock["Id"] == id
}

number Clamp(number value, number high) {
    if (value > high) {
        return high
    }
    return value
}
