<< Com !client e sem export, é um LocalScript.
!client
link @roblox.Players as Players
link "../shared/Config.clp" as Config

Player me = Players.LocalPlayer
post(Config.Welcome(me.Name, Config.START_COINS))
