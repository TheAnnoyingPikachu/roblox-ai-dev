--!strict
-- A Wheel Duel round on the stage preview, played by a bot and watched, or by a person (decision 0199, P5): the run is
-- `WheelDuelRules`' own, made here from the sheet and the seed the server sent with the "wheel" message. Each input
-- `apply` takes returns a batch of events, and the run is already at the end of it, so the batch is played as a queue:
-- every event does its bit on the models (`WheelActors`), says it on the screen (`hooks.caption`), updates what the
-- screen has reached (`hooks.shown`), and holds the stage for `WheelShow.gap` seconds. The bot gives the next input only
-- when the queue is empty, and the client's rules judge it (it pays nothing). The rules have no round limit, so this
-- ends a fight that passes ROUND_CAP rounds. With `hooks.play` (P5b) the input comes from the person's own screens
-- (`WheelPlay`) in the bot's place, and the holds that come before an input are shorter. A person's round is judged by
-- the server (P6): this run is a mirror of the server's, each input is sent (`wheel_input`), and the run takes what the
-- judge answers (`WheelRound.answer`, from the "wheel" message), so a QTE counts the server's hits and a refusal ends
-- the round.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local W = require(Shared:WaitForChild("WheelDuelRules"))
local WheelJudge = require(Shared:WaitForChild("WheelJudge"))
local WheelShow = require(Shared:WaitForChild("WheelShow"))
local WheelActors = require(script.Parent:WaitForChild("WheelActors"))
local WheelPlay = require(script.Parent:WaitForChild("WheelPlay"))
local WheelStage = require(script.Parent:WaitForChild("WheelStage"))
local request = ReplicatedStorage:WaitForChild("StationsRemotes"):WaitForChild("Request") :: RemoteFunction

-- Where the round has got to on the screen (what the HUD's round line and chips say), moved by each event as it plays.
export type Status = {
	fight: number,
	round: number, -- 0 before the first round starts
	chain: number, -- the QTE chain's bonus so far this round (0.1 a QTE above a Miss), as the rules count it
	label: string, -- "ROLL 2/4", "ORDER", "QTE", "PLAY", "LEGION", or none
	active: number, -- the team animal whose turn it is, or 0
	offer: boolean, -- that animal has power to spend
}

export type Hooks = {
	caption: (line: string, small: string?) -> (),
	shown: (s: WheelShow.Shown) -> (),
	status: ((s: Status) -> ())?,
	finished: (result: string) -> (),
	play: WheelPlay.Play?, -- a person's screens; none means the bot
	asking: ((phase: string) -> ())?, -- the person is about to be asked for an input in this phase (the lesson's prompts, P13d)
}

local WheelRound = {}

local ROUND_CAP = 12
local BEAT_SECONDS = 40 -- how often the server is told a round is under way (its idle limit is 300 s)
local POLICY: WheelShow.Policy = { hit = 0.75, aim = 0.6 } -- the bot: 3 beats in 4 land, 3 taps in 5 are aimed
local GRADE_TONE = { perfect = "gold", great = "blue", good = "good", miss = "bad" } :: { [string]: string }

local IDLE_BEAT = 240 -- a person's round stops telling the server it lives after this long without an input
local ANSWER_WAIT = 10 -- seconds the judge's answer is waited for, once the server has taken an input
local token = 0
local live = false
local playing: WheelPlay.Play? = nil
local answers: { [number]: any } = {} -- the judge's answers by `seq`, as they arrive (the round takes its own)

local function dice(seed: number): () -> number
	local x = seed * 7919 + 1
	return function()
		x = (x * 48271) % 2147483647
		return x / 2147483647
	end
end

local side = { me = 1, foe = 2 } :: { [string]: number }

-- Play a round of `show` (WheelShow.setup's sheet) from `seed`, until it ends or `stop`.
function WheelRound.begin(show: WheelShow.Sheet, seed: number, hooks: Hooks)
	WheelRound.stop()
	local play = hooks.play
	local run, why = W.new(show.fighters, seed, WheelShow.options(show.fight, show))
	if run == nil then
		hooks.caption("Could not start a round", why)
		hooks.finished("stopped")
		return
	end
	token += 1
	live = true
	playing = play
	table.clear(answers)
	if play then
		play.start()
	end
	local mine = token
	local seq = 0 -- inputs sent to the judge
	local lastInput = os.clock()
	local rnd = dice(seed)
	local shown = WheelShow.shown(run)
	local status: Status = { fight = 1, round = 0, chain = 0, label = "", active = 0, offer = false }
	local rolls, rollN = 0, 0 -- the animals that roll this round, and how many have

	local function name(s: string, i: number): string
		if s == "me" then
			local m = WheelStage.model(1, i)
			return (m and m:GetAttribute("StageName") :: string?) or show.fighters[i].id
		end
		return show.fight.foes[i].name or show.fight.foes[i].id
	end
	-- the foe now striking and who it strikes (foeRoll names them; the parry's events follow it)
	local striker, primary = 0, 1
	local graded: { [number]: string } = {} -- the grade each animal's press earned this round, for its attack's look

	local function handle(e: W.Event)
		local t = e.t
		if t == "fightStart" then
			status.fight = e.fight
			hooks.caption(e.name, `{e.foes} foes`)
		elseif t == "roundStart" then
			if play then
				play.clear()
			end
			rolls, rollN = 0, 0
			for _, u in shown.me do
				rolls += if u.down then 0 else 1
			end
			status.round, status.chain, status.label, status.active, status.offer = e.round, 0, "", 0, false
			hooks.caption(`ROUND {e.round}`)
		elseif t == "rollOffer" then
			status.active, status.offer, status.label = e.unit, true, `ROLL {rollN + 1}/{rolls}`
			hooks.caption(`{name("me", e.unit)}: power ready`, `level {e.level}: unleash it, or spin`)
		elseif t == "spin" then
			rollN += 1
			status.active, status.offer, status.label = e.unit, false, `ROLL {rollN}/{rolls}`
			hooks.caption(`{name("me", e.unit)} spins`)
		elseif t == "special" then
			rollN += 1
			status.active, status.offer, status.label = e.unit, false, `ROLL {rollN}/{rolls}`
			hooks.caption(`{name("me", e.unit)} unleashes`, WheelShow.label(e.id))
			WheelActors.say(1, e.unit, WheelShow.label(e.id), "gold")
		elseif t == "stop" then
			hooks.caption(
				`{name("me", e.unit)}: {WheelShow.label(e.card)}`,
				if e.slot == "move" then "move reel" else "card reel"
			)
		elseif t == "rolled" then
			hooks.caption(`{name("me", e.unit)}: {WheelShow.label(e.move)}`, WheelShow.label(e.card))
		elseif t == "redraw" then
			hooks.caption(`{name("me", e.unit)} redraws the {e.which} reel`)
		elseif t == "phase" then
			if play then
				play.clear()
			end
			status.label = if e.name == "order" then "ORDER" elseif e.name == "play" then "PLAY" else "LEGION"
			status.active, status.offer = 0, false
			hooks.caption(
				if e.name == "order" then "ORDER" elseif e.name == "play" then "THE PLAYS" else "THE LEGION STRIKES"
			)
		elseif t == "order" then
			local names = {}
			for _, u in e.list do
				table.insert(names, name("me", u))
			end
			status.label = "AIM" -- (a move that needs a target asks for one next)
			hooks.caption("ORDER", table.concat(names, "  >  "))
		elseif t == "qteStart" then
			local s = e.spec
			status.label, status.active = if s.parry then "PARRY" else "QTE", if s.parry then 0 else s.unit
			if s.parry then
				hooks.caption(`PARRY {name("foe", s.foe)}`, `{string.upper(s.kind)} x{s.n}`)
			else
				hooks.caption(`{name("me", s.unit)}: {string.upper(s.kind)} x{s.n}`)
			end
		elseif t == "grade" then
			local word = string.upper(e.grade)
			status.chain = if e.grade == "miss" then 0 else e.chain + W.K.bonus.CHAIN
			hooks.caption(`{name("me", e.unit)}: {word}`, `{e.hits} of {e.n}`)
			WheelActors.say(1, e.unit, word, GRADE_TONE[e.grade])
			graded[e.unit] = e.grade
		elseif t == "qteSkip" then
			if e.why == "skull" then
				status.chain = 0 -- (the rules break the chain on a Skull; a move with no target does not)
			end
		elseif t == "aimOffer" then
			status.label = "AIM" -- (a lone animal gets no order phase; this is its first wait for the person)
		elseif t == "act" then
			status.active = e.unit
			WheelActors.lunge(
				1,
				e.unit,
				if e.side then side[e.side] else nil,
				e.to,
				if e.special then "magic" else nil,
				e.id,
				graded[e.unit]
			)
			graded[e.unit] = nil
		elseif t == "dmg" then
			WheelShow.apply(shown, e)
			if e.side == "me" and e.ko and rollN == 0 then
				rolls = math.max(0, rolls - 1) -- (a Bleed tick at the round's start: that animal does not roll)
			end
			local s = side[e.side]
			local u = (if s == 1 then shown.me else shown.foe)[e.unit]
			WheelActors.hit(s, e.unit, e.amount, e.big, e.ko, u.hp)
		elseif t == "heal" then
			WheelShow.apply(shown, e)
			if e.amount > 0 then
				local s = side[e.side]
				WheelActors.heal(s, e.unit, (if s == 1 then shown.me else shown.foe)[e.unit].hp)
			end
		elseif t == "revive" then
			WheelShow.apply(shown, e)
			WheelActors.revive(e.unit, e.hp)
		elseif t == "power" then
			WheelShow.apply(shown, e)
		elseif t == "text" then
			WheelActors.say(side[e.side], e.unit, e.text, e.tone)
		elseif t == "foeRoll" then
			striker, primary = e.foe, e.primary or 1
			if e.skip then
				hooks.caption(`{name("foe", e.foe)}: SKULL`, "nothing happens")
			else
				hooks.caption(`{name("foe", e.foe)}: {WheelShow.label(e.move)}`, WheelShow.label(e.card))
				WheelActors.say(2, e.foe, WheelShow.label(e.move), "bad")
			end
		elseif t == "foeStun" then
			hooks.caption(`{name("foe", e.foe)} is stunned`)
			WheelActors.say(2, e.foe, "STUNNED", "blue")
		elseif t == "parryResult" then
			hooks.caption(`PARRY: {string.upper(e.grade)}`, `{e.hits} of {e.n}`)
			WheelActors.say(1, primary, `PARRY {string.upper(e.grade)}`, GRADE_TONE[e.grade])
			WheelActors.lunge(2, striker, 1, primary)
		elseif t == "fightEnd" then
			if play then
				play.clear()
			end
			status.label, status.active, status.offer = "", 0, false
			hooks.caption(if e.result == "won" then "VICTORY" else "DEFEAT")
		end
		hooks.shown(shown)
		if hooks.status then
			hooks.status(status)
		end
	end

	-- A person's input, judged: sent with its count, then the judge's answer is waited for. Gives the input as the rules
	-- took it, or nil and the reason.
	local function judged(input: any): (any?, string)
		seq += 1
		local n = seq
		local kind, num, text = WheelJudge.encode(input)
		local called, ok, code = pcall(request.InvokeServer, request, "wheel_input", n, kind, num, text)
		if not called then
			return nil, tostring(ok)
		elseif not ok then
			return nil, tostring(code)
		end
		local deadline = os.clock() + ANSWER_WAIT
		while answers[n] == nil do
			if token ~= mine or os.clock() > deadline then
				return nil, "no answer"
			end
			task.wait()
		end
		return answers[n], ""
	end

	task.spawn(function() -- the keepalive: a round outlasts the idle sweep
		while token == mine and live do
			if play == nil or os.clock() - lastInput < IDLE_BEAT then
				pcall(request.InvokeServer, request, "wheel_beat")
			end
			task.wait(BEAT_SECONDS)
		end
	end)
	task.spawn(function()
		if play then -- the judge's reels clock starts when this is answered, so no stop of the round can come before it
			pcall(request.InvokeServer, request, "wheel_beat", 1)
			if token ~= mine then
				return
			end
		end
		hooks.shown(shown)
		if hooks.status then
			hooks.status(status)
		end
		local batch = run.opening
		while token == mine do
			for _, e in batch do
				if token ~= mine then
					return
				end
				handle(e)
				local g = WheelShow.gap(e, play ~= nil)
				if g > 0 then
					task.wait(g)
				end
			end
			if token ~= mine then
				return
			elseif run.phase == "over" then
				break
			elseif run.round > ROUND_CAP and not show.lesson then -- (the intro's lesson has no cap: only its win ends it)
				hooks.caption("TOO LONG", `no end after {ROUND_CAP} rounds`)
				break
			end
			local taken, ev, refusal = false, {} :: { W.Event }, ""
			if play then
				if hooks.asking then
					hooks.asking(run.phase)
				end
				local input = play.ask(run, name)
				if token ~= mine then
					return
				elseif input == nil then
					hooks.caption("The round stopped")
					break
				end
				lastInput = os.clock()
				local applied, refused = judged(input)
				if token ~= mine then
					return
				elseif applied == nil then
					hooks.caption("The server did not take that", refused)
					break
				end
				taken, ev = W.apply(run, applied :: W.Input)
				refusal = tostring(ev[1] and ev[1].why)
			else
				local ok, input = pcall(WheelShow.bot, run, POLICY, rnd)
				if ok then
					taken, ev = W.apply(run, input :: W.Input)
				end
				refusal = if ok then tostring(ev[1] and ev[1].why) else tostring(input)
			end
			if not taken then
				hooks.caption(if play then "That did not work" else "The bot got stuck", refusal)
				break
			end
			batch = ev
		end
		if token == mine then
			live = false
			playing = nil
			if play then
				play.stop()
			end
			status.label, status.active, status.offer = "", 0, false
			if hooks.status then
				hooks.status(status)
			end
			hooks.finished(run.result or "stopped")
		end
	end)
end

-- The judge's answer to input `seq` (the "wheel" message's `answer`): what the server's rules took, to be applied to the
-- run here.
function WheelRound.answer(n: number, applied: any)
	answers[n] = applied
end

function WheelRound.running(): boolean
	return live
end

-- End the round on the screen at once (it does not touch the models: a new stage replaces them).
function WheelRound.stop()
	token += 1
	live = false
	local play = playing
	playing = nil
	if play then
		play.stop()
	end
end

return WheelRound
