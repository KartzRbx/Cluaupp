<<[ Dados salvos no DataStore: uma sessão por vez em cada chave, salvos de
    tempos em tempos e de novo quando a sessão acaba ou o servidor fecha.

    A API é a do ProfileStore, de loleris / MAD STUDIO
    (https://github.com/MadStudioRoblox/ProfileStore). O código é do Cluaupp, e
    o formato do que fica salvo é outro. O que muda está em docs/libs.md.

    Nada que não foi lido direito é escrito por cima do que estava salvo.
]>>
!server
!as DataServiceV2

link @clpp.text as Text
link @clpp.time as Time
link @roblox.DataStoreService as DataStoreService
link @roblox.HttpService as HttpService
link @roblox.MessagingService as MessagingService
link @roblox.RunService as RunService
link "./Schema.clp" as Schema
link "./Signal.clp" as Signal

const number SAVE_ATTEMPTS = 4

<< Os mesmos nomes e valores do original; SetConstant troca.
dictionary<string, number> Constants = {
    << Entre um salvamento e outro.
    AUTO_SAVE_PERIOD = 300,
    << Entre um pedido da sessão e outro, e entre os dois primeiros.
    LOAD_REPEAT_PERIOD = 10,
    FIRST_LOAD_REPEAT = 5,
    << Quanto esperar o outro servidor antes de tomar a sessão dele.
    SESSION_STEAL = 40,
    << Uma sessão sem salvar há tanto tempo é de um servidor que caiu.
    ASSUME_DEAD = 630,
    << Quando desistir, se o pedido não tem Cancel.
    START_SESSION_TIMEOUT = 120,
    CRITICAL_STATE_ERROR_COUNT = 5,
    CRITICAL_STATE_ERROR_EXPIRE = 120,
    CRITICAL_STATE_EXPIRE = 120,
    MAX_MESSAGE_QUEUE = 1000
}

<< O que o OnError conta.
export def StoreError {
    string Message
    string StoreName
    string ProfileKey
}

<< O servidor que está com a sessão.
export def Session {
    number PlaceId
    string JobId
}

export def SessionParams {
    << Chamada de vez em quando: true desiste do pedido.
    optional<func<bool>> Cancel = null
    << Toma a sessão sem esperar o outro servidor. Só para depurar.
    bool Steal
}

<< O servidor está fechando.
export bool IsClosing
<< O DataStore falhou várias vezes há pouco tempo.
export bool IsCriticalState
<< "NotReady", "NoInternet", "NoAccess" ou "Access".
export string DataStoreState = "NotReady"
export const Signal.Signal<StoreError> OnError = {}
export const Signal.Signal<bool> OnCriticalToggle = {}

<< Uma sessão aberta aqui, sem o tipo dos dados.
def Opened {
    func<void> Save
    func<string, void> End
}

dictionary<string, Opened> Sessions = {}
<< Chamadas ao DataStore que o servidor espera antes de fechar.
number Working = 0
bool IsChecking = false
bool IsListening = false
<< Quando foi cada falha recente.
array<float> Failures = {}
float CriticalAt = 0.0
<< Os dados do Mock, e os do Studio sem acesso ao DataStore.
dictionary<string, any> Memory = {}

def Message {
    string Id
    any Content
    bool IsProcessed
}

<< O que uma chamada ao DataStore descobriu.
def Attempt {
    bool IsDone
    << Outra sessão está com os dados.
    bool IsBusy
    << Outro pedido passou na frente.
    bool IsOvertaken
    << A sessão não é mais nossa.
    bool IsLost
    << Outro servidor pediu a sessão.
    bool IsRequested
    << Por que não dá para usar o que está salvo.
    string Problem
    any Record
    << A sessão que estava lá antes.
    any Previous
}

export def Profile<T> {
    << Mude os campos direto: `profile.Data.Coins += 5`.
    T Data
    << O último Data que chegou ao DataStore.
    T LastSavedData
    << Quando o profile foi criado (Unix).
    float FirstSessionTime
    number SessionLoadCount
    optional<Session> Session = null
    array<number> UserIds
    string Key
    ProfileStore<T> ProfileStore
    << Antes de cada salvamento.
    Signal.Event OnSave = {}
    << Antes do último: "Manual", "External" ou "Shutdown".
    Signal.Signal<string> OnLastSave = {}
    << O que mudar daqui para a frente não é mais salvo.
    Signal.Event OnSessionEnd = {}
    << Depois de cada salvamento que deu certo, com o que foi salvo.
    Signal.Signal<T> OnAfterSave = {}

    << Daqui para baixo é interno. O Id é o de cada sessão, não o do servidor:
    << quem sai e volta para o mesmo servidor também espera o último salvamento.
    string Id
    bool IsOpen
    bool IsEnding
    bool IsSaving
    << Quantas vezes já foi salvo: um salvamento atrasado não passa por cima de
    << um mais novo.
    number Turn
    array<Message> Messages
    array<func<any, func<void>, void>> Handlers

    << Se o que mudar no Data ainda vai ser salvo.
    bool IsActive() {
        return @IsOpen
    }

    << Um campo novo do def já chega com o valor padrão, então não sobra nada
    << para preencher. Existe para o código do original continuar valendo.
    void Reconcile() {
    }

    void AddUserId(number userId) {
        if (find(@UserIds, userId) < 0) {
            push(@UserIds, userId)
        }
    }

    void RemoveUserId(number userId) {
        number at = find(@UserIds, userId)
        if (at >= 0) {
            remove(@UserIds, at)
        }
    }

    << Salva agora, sem parar a tarefa.
    void Save() {
        guard (@IsOpen and not @IsEnding and not @IsSaving) else {
            return
        }
        @IsSaving = true
        @OnSave.Fire()
        @IsSaving = false
        << O OnSave pode ter acabado com a sessão.
        if (@IsOpen) {
            @Commit(false)
        }
    }

    << Salva pela última vez e solta a sessão, sem parar a tarefa.
    void EndSession() {
        @End("Manual")
    }

    void End(string reason) {
        guard (@IsOpen and not @IsEnding) else {
            return
        }
        @IsEnding = true
        @OnSave.Fire()
        @OnLastSave.Fire(reason)
        if (@IsOpen) {
            @Commit(true)
        }
    }

    << Copia o que vai ser salvo agora e grava em outra tarefa.
    void Commit(bool isLast) {
        any saved = null
        try {
            saved = @ProfileStore.Schema.Save(@Data)
        } catch (reason) {
            << Um valor que não dá para salvar: fica o último que deu certo.
            Report(@ProfileStore.Name, @Key, "" .: reason)
        }
        << A mensagem só sai do DataStore junto com o que ela mudou no Data.
        array<string> processed = {}
        if (saved != null) {
            for (Message message in @Messages) {
                if (message.IsProcessed) {
                    push(processed, message.Id)
                }
            }
        }
        @Turn += 1
        number turn = @Turn
        Working += 1
        if (isLast) {
            @Close()
        }
        spawn(func() {
            @ProfileStore.Write(@this, saved, processed, turn, isLast)
            Working -= 1
        })
    }

    void Close() {
        @IsOpen = false
        remove(Sessions, @Id)
        @OnSessionEnd.Fire()
    }

    << Recebe as mensagens do MessageAsync, as que já chegaram e as próximas.
    << Quem cuidou de uma chama o segundo argumento.
    void MessageHandler(func<any, func<void>, void> handler) {
        push(@Handlers, handler)
        for (Message message in @Messages) {
            Deliver(message, handler)
        }
    }

    << As mensagens que vieram com um salvamento.
    void Receive(any list, array<string> processed) {
        array<Message> kept = {}
        array<string> known = {}
        for (Message message in @Messages) {
            push(known, message.Id)
            if (find(processed, message.Id) < 0) {
                push(kept, message)
            }
        }
        array<Message> fresh = MessagesOf(list, known)
        for (Message message in fresh) {
            push(kept, message)
        }
        @Messages = kept
        for (Message message in fresh) {
            for (func<any, func<void>, void> handler in @Handlers) {
                Deliver(message, handler)
            }
        }
    }

    << Só para um profile do GetAsync ou do VersionQuery: grava o Data mesmo
    << que outro servidor esteja com a sessão, e acaba com ela.
    void SetAsync() {
        if (@Id != "") {
            report("DataServiceV2: SetAsync é só para o profile de um GetAsync ou de um VersionQuery")
        }
        @ProfileStore.Overwrite(@this)
    }
}

<< As versões salvas de uma chave, uma por NextAsync.
export def VersionQuery<T> {
    << Tudo aqui é interno. O ProfileStore é any porque o Luau não aceita três
    << tipos genéricos em círculo.
    any ProfileStore
    string Key
    optional<Enum.SortDirection> SortDirection = null
    any MinDate
    any MaxDate
    << O que o Roblox devolveu, página por página.
    any Pages
    array<any> Items
    number Next

    << A próxima versão, ou null quando acabaram.
    optional<Profile<T>> NextAsync() {
        optional<DataStore> source = @ProfileStore.Source()
        if (source == null) {
            return null
        }
        try {
            if (@Pages == null) {
                @Pages = source.ListVersionsAsync(@Key, @SortDirection, Millis(@MinDate), Millis(@MaxDate))
                @Items = @Pages.GetCurrentPage()
            }
            while (true) {
                while (@Next < len(@Items)) {
                    any item = @Items[@Next]
                    @Next += 1
                    if (not item["IsDeleted"]) {
                        return @ProfileStore.GetAsync(@Key, item["Version"])
                    }
                }
                if (@Pages["IsFinished"]) {
                    return null
                }
                @Pages.AdvanceToNextPageAsync()
                @Items = @Pages.GetCurrentPage()
                @Next = 0
            }
        } catch (reason) {
            Fail(@ProfileStore.Name, @Key, "" .: reason)
        }
        return null
    }
}

export def ProfileStore<T> {
    << O nome do DataStore. Trocar o nome começa tudo do zero.
    string Name
    << Mudanças no formato, uma função por versão, sempre no fim da lista. Cada
    << uma recebe a tabela salva e devolve a tabela no formato seguinte.
    array<func<any, any>> Steps
    << O Cluaupp preenche. Daqui para baixo é interno.
    Schema.Schema<T> Schema
    bool IsMock
    optional<ProfileStore<T>> Mirror = null
    optional<DataStore> Opened = null

    << O mesmo ProfileStore, mas guardando só na memória do servidor.
    ProfileStore<T> Mock() {
        if (@IsMock) {
            return @this
        }
        optional<ProfileStore<T>> mirror = @Mirror
        if (mirror != null) {
            return mirror
        }
        ProfileStore<T> made = ProfileStore<T> { Name = @Name, Steps = @Steps, Schema = @Schema, IsMock = true }
        @Mirror = made
        return made
    }

    << Abre a sessão de uma chave. Se outro servidor está com ela, pede que ele
    << salve e solte. null quando não deu: o normal é tirar o jogador do jogo.
    optional<Profile<T>> StartSessionAsync(string profileKey, optional<SessionParams> params) {
        if (@Name == "" or profileKey == "") {
            report("DataServiceV2: falta o Name do ProfileStore ou a chave do profile")
        }
        optional<func<bool>> cancel = null
        bool isSteal = false
        if (params != null) {
            cancel = params.Cancel
            isSteal = params.Steal
        }
        if (@Source() != null) {
            Listen()
        }
        string id = HttpService.GenerateGUID(false)
        float start = Time.now()
        << Desde quando esperamos outro servidor.
        float busySince = 0.0
        number errors = 0
        while (not IsClosing) {
            if (cancel != null) {
                if (cancel()) {
                    break
                }
            } else if (Time.now() - start >= Constants["START_SESSION_TIMEOUT"]) {
                Report(@Name, profileKey, "a sessão não abriu a tempo")
                break
            }
            bool isForced = isSteal or (busySince > 0.0 and Time.now() - busySince >= Constants["SESSION_STEAL"])
            Attempt attempt = Attempt {}
            number pause = Constants["LOAD_REPEAT_PERIOD"]
            Working += 1
            try {
                @Claim(attempt, profileKey, id, isForced, busySince > 0.0)
            } catch (reason) {
                attempt.IsDone = false
                attempt.IsBusy = false
                Fail(@Name, profileKey, "" .: reason)
                errors += 1
                pause = Least(errors * 2, pause)
            }
            if (attempt.IsDone) {
                optional<Profile<T>> profile = @Finish(profileKey, id, attempt.Record, cancel)
                Working -= 1
                << Quem perdeu a sessão descobre já, e não só no próximo salvamento.
                Notify(attempt.Previous)
                return profile
            }
            Working -= 1
            if (attempt.Problem != "") {
                Report(@Name, profileKey, attempt.Problem)
                return null
            }
            if (attempt.IsOvertaken) {
                return null
            }
            if (attempt.IsBusy) {
                if (busySince == 0.0) {
                    busySince = Time.now()
                    pause = Constants["FIRST_LOAD_REPEAT"]
                }
                Notify(attempt.Previous)
            }
            wait(pause)
        }
        if (busySince > 0.0) {
            @Release(profileKey, id)
        }
        return null
    }

    << Pega a sessão, ou deixa o pedido para quem está com ela.
    void Claim(Attempt attempt, string key, string id, bool isForced, bool hasAsked) {
        @Change(key, func(any old) -> any {
            << O Roblox pode chamar esta função de novo: ela recomeça do zero.
            attempt.IsDone = false
            attempt.IsBusy = false
            attempt.IsOvertaken = false
            attempt.Problem = @ProblemOf(old)
            if (attempt.Problem != "") {
                return null
            }
            any record = old
            if (record == null) {
                record = @NewRecord()
            }
            attempt.Record = record
            any current = record["Session"]
            << Se já é nossa, foi uma tentativa que falhou mas chegou.
            bool isOurs = Holds(record, id)
            attempt.Previous = isOurs ? null : current
            if (hasAsked and not isOurs and record["Request"] != id) {
                attempt.IsOvertaken = true
                return null
            }
            if (current != null and not isForced and not isOurs) {
                if (Time.now() - current["At"] < Constants["ASSUME_DEAD"]) {
                    attempt.IsBusy = true
                    record["Request"] = id
                    return record
                }
            }
            if (not isOurs) {
                record["Loads"] += 1
            }
            record["Request"] = null
            record["Session"] = { Id = id, At = Time.now(), Turn = 0, PlaceId = Game.PlaceId, JobId = Game.JobId }
            attempt.IsDone = true
            return record
        })
    }

    << A sessão é nossa: vira um Profile, ou é solta se não der.
    optional<Profile<T>> Finish(string key, string id, any record, optional<func<bool>> cancel) {
        optional<Profile<T>> made = @Read(key, record)
        bool isUnwanted = IsClosing
        if (cancel != null and not isUnwanted) {
            try {
                isUnwanted = cancel()
            } catch (reason) {
                Report(@Name, key, "Cancel: " .: reason)
                isUnwanted = true
            }
        }
        if (made == null or isUnwanted) {
            << O que está salvo fica como está: só a sessão sai.
            @Release(key, id)
            return null
        }
        made.Id = id
        made.IsOpen = true
        made.Session = Session { PlaceId = Game.PlaceId, JobId = Game.JobId }
        made.Messages = MessagesOf(record["Messages"], array<string>())
        Profile<T> profile = made
        Sessions[id] = Opened {
            Save = func() -> void {
                profile.Save()
            },
            End = func(string reason) -> void {
                profile.End(reason)
            }
        }
        spawn(func() {
            while (profile.IsOpen) {
                wait(Constants["AUTO_SAVE_PERIOD"])
                profile.Save()
            }
        })
        return profile
    }

    << O que está salvo, num Profile sem sessão. null se não dá para usar.
    optional<Profile<T>> Read(string key, any record) {
        try {
            T data = @Schema.New()
            T last = @Schema.New()
            any saved = record["Data"]
            if (saved != null) {
                number version = record["Version"]
                for (number step in version .. len(@Steps)) {
                    saved = @Steps[step](saved)
                }
                data = @Schema.Load(saved)
                last = @Schema.Load(saved)
            }
            Profile<T> made = Profile<T> { Data = data, LastSavedData = last, Key = key, ProfileStore = @this }
            made.FirstSessionTime = record["Created"]
            made.SessionLoadCount = record["Loads"]
            array<any> users = record["UserIds"]
            for (any user in users) {
                push(made.UserIds, user)
            }
            any current = record["Session"]
            if (current != null) {
                made.Session = Session { PlaceId = current["PlaceId"], JobId = current["JobId"] }
            }
            return made
        } catch (reason) {
            Report(@Name, key, "" .: reason)
        }
        return null
    }

    << Por que não dá para usar um valor do DataStore. "" quando dá.
    string ProblemOf(any record) {
        if (record == null) {
            return ""
        }
        if (not record:is<dictionary>) {
            return "não foi salvo pelo DataServiceV2 do Cluaupp"
        }
        if (record["Version"] == null or record["Loads"] == null) {
            return "não foi salvo pelo DataServiceV2 do Cluaupp"
        }
        if (record["Version"] > len(@Steps)) {
            return "foi salvo por uma versão mais nova do jogo"
        }
        return ""
    }

    any NewRecord() {
        dictionary<string, any> record = {}
        array<any> none = {}
        array<any> empty = {}
        record["Version"] = len(@Steps)
        record["Created"] = Time.now()
        record["Loads"] = 0
        record["UserIds"] = none
        record["Messages"] = empty
        return record
    }

    << Tira a sessão ou o pedido desse id, sem mexer nos dados.
    void Release(string key, string id) {
        Working += 1
        @Try(key, func(any old) -> any {
            if (old == null) {
                return null
            }
            any record = old
            if (Holds(record, id)) {
                record["Session"] = null
                return record
            }
            if (record["Request"] == id) {
                record["Request"] = null
                return record
            }
            return null
        })
        Working -= 1
    }

    << Grava os dados e renova (ou solta) a sessão. Sem `saved`, os dados do
    << DataStore ficam como estão.
    void Write(Profile<T> profile, any saved, array<string> processed, number turn, bool isLast) {
        Attempt attempt = Attempt {}
        bool isDone = @Try(profile.Key, func(any old) -> any {
            attempt.IsLost = not Holds(old, profile.Id)
            attempt.IsDone = false
            attempt.IsRequested = false
            if (attempt.IsLost) {
                return null
            }
            any record = old
            any current = record["Session"]
            if (current["Turn"] > turn) {
                return null
            }
            if (saved != null) {
                record["Data"] = saved
                record["Version"] = len(@Steps)
                record["UserIds"] = profile.UserIds
                record["Messages"] = Without(record["Messages"], processed)
            }
            attempt.IsRequested = record["Request"] != null
            attempt.IsDone = true
            attempt.Record = record
            if (isLast) {
                record["Session"] = null
            } else {
                current["At"] = Time.now()
                current["Turn"] = turn
            }
            return record
        })
        if (not isDone) {
            return
        }
        if (attempt.IsLost) {
            << Outro servidor abriu a sessão: salvar daqui apagaria o de lá.
            if (profile.IsOpen) {
                profile.Close()
            }
            return
        }
        guard (attempt.IsDone) else {
            return
        }
        if (saved != null) {
            profile.LastSavedData = @Schema.Load(saved)
            profile.OnAfterSave.Fire(profile.LastSavedData)
        }
        if (profile.IsOpen) {
            profile.Receive(attempt.Record["Messages"], processed)
            if (attempt.IsRequested) {
                profile.End("External")
            }
        }
    }

    << Lê sem abrir a sessão. `version` é uma versão antiga da chave, ou null
    << para a atual. null quando não há nada salvo ou não deu para ler.
    optional<Profile<T>> GetAsync(string profileKey, optional<string> version) {
        optional<DataStore> source = @Source()
        float start = Time.now()
        number errors = 0
        while (not IsClosing) {
            try {
                any record = null
                if (source == null) {
                    record = @Remembered(profileKey)
                } else if (version != null) {
                    record = source.GetVersionAsync(profileKey, version)
                } else {
                    record = source.GetAsync(profileKey)
                }
                string problem = @ProblemOf(record)
                if (problem != "") {
                    Report(@Name, profileKey, problem)
                    return null
                }
                if (record == null) {
                    return null
                }
                if (record["Data"] == null) {
                    return null
                }
                return @Read(profileKey, record)
            } catch (reason) {
                Fail(@Name, profileKey, "" .: reason)
            }
            if (Time.now() - start >= Constants["START_SESSION_TIMEOUT"]) {
                break
            }
            errors += 1
            wait(Least(errors * 2, Constants["LOAD_REPEAT_PERIOD"]))
        }
        return null
    }

    << As versões antigas de uma chave. As datas são DateTime, milissegundos
    << (Unix) ou null.
    VersionQuery<T> VersionQuery(string profileKey, optional<Enum.SortDirection> sortDirection, any minDate, any maxDate) {
        return VersionQuery<T> { ProfileStore = @this, Key = profileKey, SortDirection = sortDirection, MinDate = minDate, MaxDate = maxDate }
    }

    void Overwrite(Profile<T> profile) {
        any saved = null
        try {
            saved = @Schema.Save(profile.Data)
        } catch (reason) {
            Report(@Name, profile.Key, "" .: reason)
            return
        }
        Attempt attempt = Attempt {}
        Working += 1
        bool isDone = @Try(profile.Key, func(any old) -> any {
            attempt.IsDone = false
            attempt.Problem = @ProblemOf(old)
            if (attempt.Problem != "") {
                return null
            }
            any record = old
            if (record == null) {
                record = @NewRecord()
            }
            attempt.Record = record["Session"]
            record["Data"] = saved
            record["Version"] = len(@Steps)
            record["UserIds"] = profile.UserIds
            record["Session"] = null
            attempt.IsDone = true
            return record
        })
        Working -= 1
        if (isDone and attempt.IsDone) {
            << Quem estava com a sessão descobre que a perdeu.
            Notify(attempt.Record)
        } else if (attempt.Problem != "") {
            Report(@Name, profile.Key, attempt.Problem)
        }
    }

    << Manda uma mensagem (um dicionário simples) para um profile, esteja ele
    << aberto ou não. Falso quando não deu.
    bool MessageAsync(string profileKey, any message) {
        guard (not IsClosing) else {
            return false
        }
        string id = HttpService.GenerateGUID(false)
        Attempt attempt = Attempt {}
        Working += 1
        bool isDone = @Try(profileKey, func(any old) -> any {
            attempt.IsDone = false
            attempt.Problem = @ProblemOf(old)
            if (attempt.Problem != "") {
                return null
            }
            any record = old
            if (record == null) {
                record = @NewRecord()
            }
            array<any> kept = {}
            array<any> queue = record["Messages"]
            number first = len(queue) + 1 - Constants["MAX_MESSAGE_QUEUE"]
            for (number i in 0 .. len(queue)) {
                << Uma tentativa que falhou pode ter chegado mesmo assim.
                if (i >= first and queue[i]["Id"] != id) {
                    push(kept, queue[i])
                }
            }
            dictionary<string, any> item = {}
            item["Id"] = id
            item["Content"] = message
            push(kept, item)
            record["Messages"] = kept
            attempt.Record = record["Session"]
            attempt.IsDone = true
            return record
        })
        Working -= 1
        if (attempt.Problem != "") {
            Report(@Name, profileKey, attempt.Problem)
        }
        if (isDone and attempt.IsDone) {
            Notify(attempt.Record)
            return true
        }
        return false
    }

    << Apaga a chave do DataStore. Falso quando não deu.
    bool RemoveAsync(string profileKey) {
        guard (not IsClosing) else {
            return false
        }
        optional<DataStore> source = @Source()
        if (source == null) {
            remove(Memory, @Place(profileKey))
            return true
        }
        try {
            source.RemoveAsync(profileKey)
            return true
        } catch (reason) {
            Fail(@Name, profileKey, "" .: reason)
        }
        return false
    }

    << O DataStore, ou null quando os dados ficam na memória.
    optional<DataStore> Source() {
        if (@IsMock) {
            return null
        }
        CheckAccess()
        if (DataStoreState != "Access") {
            return null
        }
        if (@Opened == null) {
            @Opened = DataStoreService.GetDataStore(@Name)
        }
        return @Opened
    }

    string Place(string key) {
        return (@IsMock ? "mock/" : "live/") .: @Name .: "/" .: key
    }

    any Remembered(string key) {
        string place = @Place(key)
        if (find(Memory, place)) {
            return Memory[place]
        }
        return null
    }

    << O UpdateAsync, ou a memória. `change` devolve null para não gravar.
    void Change(string key, func<any, any> change) {
        optional<DataStore> source = @Source()
        if (source != null) {
            source.UpdateAsync(key, change)
            return
        }
        any made = change(@Remembered(key))
        if (made != null) {
            Memory[@Place(key)] = made
        }
    }

    << O Change, insistindo quando o DataStore falha.
    bool Try(string key, func<any, any> change) {
        for (number turn in 1 .. SAVE_ATTEMPTS + 1) {
            try {
                @Change(key, change)
                return true
            } catch (reason) {
                Fail(@Name, key, "" .: reason)
            }
            if (turn < SAVE_ATTEMPTS) {
                wait(turn)
            }
        }
        return false
    }
}

<< Troca um dos valores internos, com os nomes do original.
export void SetConstant(string name, number value) {
    if (not find(Constants, name)) {
        report("DataServiceV2: não existe a constante " .: name)
    }
    Constants[name] = value
}

<< Um problema com uma chave: vai para o Output e para o OnError.
void Report(string storeName, string key, string message) {
    warn("DataServiceV2: " .: storeName .: "/" .: key .: ": " .: message)
    OnError.Fire({ Message = message, StoreName = storeName, ProfileKey = key })
}

<< Uma chamada ao DataStore que falhou: várias seguidas são o IsCriticalState.
void Fail(string storeName, string key, string message) {
    Report(storeName, key, message)
    float now = Time.now()
    array<float> recent = { now }
    for (float at in Failures) {
        if (now - at < Constants["CRITICAL_STATE_ERROR_EXPIRE"]) {
            push(recent, at)
        }
    }
    Failures = recent
    if (len(recent) < Constants["CRITICAL_STATE_ERROR_COUNT"]) {
        return
    }
    CriticalAt = now
    if (IsCriticalState) {
        return
    }
    IsCriticalState = true
    OnCriticalToggle.Fire(true)
    spawn(EndCriticalState)
}

void EndCriticalState() {
    while (Time.now() - CriticalAt < Constants["CRITICAL_STATE_EXPIRE"]) {
        wait(1)
    }
    IsCriticalState = false
    OnCriticalToggle.Fire(false)
}

<< No Studio o acesso ao DataStore pode estar desligado: aí os dados ficam na
<< memória. No jogo publicado ele sempre existe.
void CheckAccess() {
    while (IsChecking) {
        wait()
    }
    if (DataStoreState != "NotReady") {
        return
    }
    if (not RunService.IsStudio()) {
        DataStoreState = "Access"
        return
    }
    IsChecking = true
    string state = "Access"
    try {
        DataStoreService.GetDataStore("ProfileStore").GetAsync("ProfileStore")
    } catch (reason) {
        string message = "" .: reason
        if (Text.contains(message, "ConnectFail") or Text.contains(message, "DnsResolve")) {
            state = "NoInternet"
        } else if (Text.contains(message, "403") or Text.contains(message, "publish")) {
            state = "NoAccess"
        }
    }
    DataStoreState = state
    IsChecking = false
    if (state != "Access") {
        warn("DataServiceV2: sem acesso ao DataStore (" .: state .: "): nada do que mudar neste teste fica salvo")
    }
}

<< Cada servidor escuta o próprio JobId: quem quer uma sessão daqui, ou deixou
<< uma mensagem, manda o Id dela.
void Listen() {
    if (IsListening or Game.JobId == "") {
        return
    }
    IsListening = true
    spawn(func() {
        try {
            MessagingService.SubscribeAsync(Topic(Game.JobId), func(any message) -> void {
                any id = message["Data"]
                if (id:is<string>) {
                    SaveHere(id)
                }
            })
        } catch (reason) {
            << Sem isso o pedido só é visto no próximo salvamento.
            IsListening = false
        }
    })
}

string Topic(string jobId) {
    return "ProfileStore_" .: jobId
}

bool SaveHere(string id) {
    if (find(Sessions, id)) {
        Sessions[id].Save()
        return true
    }
    return false
}

<< Avisa quem está com uma sessão para salvar agora.
void Notify(any current) {
    if (current == null) {
        return
    }
    string id = current["Id"]
    string jobId = current["JobId"]
    if (SaveHere(id) or jobId == "" or jobId == Game.JobId) {
        return
    }
    spawn(func() {
        try {
            MessagingService.PublishAsync(Topic(jobId), id)
        } catch (reason) {
            << O outro servidor vê o pedido no próximo salvamento.
            return
        }
    })
}

void Deliver(Message message, func<any, func<void>, void> handler) {
    if (not message.IsProcessed) {
        spawn(handler, message.Content, func() -> void {
            message.IsProcessed = true
        })
    }
}

<< As mensagens salvas que ainda não estão em `known`.
array<Message> MessagesOf(any list, array<string> known) {
    array<Message> made = {}
    array<any> items = list
    for (any item in items) {
        if (find(known, item["Id"]) < 0) {
            push(made, Message { Id = item["Id"], Content = item["Content"] })
        }
    }
    return made
}

array<any> Without(any list, array<string> ids) {
    array<any> kept = {}
    array<any> items = list
    for (any item in items) {
        if (find(ids, item["Id"]) < 0) {
            push(kept, item)
        }
    }
    return kept
}

bool Holds(any record, string id) {
    if (record == null) {
        return false
    }
    any current = record["Session"]
    return current != null and current["Id"] == id
}

any Millis(any date) {
    if (date:is<DateTime>) {
        return date.UnixTimestampMillis
    }
    return date
}

number Least(number a, number b) {
    if (a < b) {
        return a
    }
    return b
}

<< O servidor vai fechar: salva todos ao mesmo tempo e espera.
void CloseAll() {
    IsClosing = true
    array<Opened> open = {}
    for (string id in Sessions) {
        push(open, Sessions[id])
    }
    for (Opened item in open) {
        item.End("Shutdown")
    }
    while (Working > 0) {
        wait()
    }
}

Game.BindToClose(CloseAll)
