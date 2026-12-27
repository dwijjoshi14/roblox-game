--!strict
--[[
	TextData.luau
	Every line of on-screen copy in MERIDIAN lives here. The voice rules are in
	docs/design/writing-bible.md. MaxLine is the hard cap from rule five: no
	line may be longer than 72 characters, including spaces and speaker labels.

	Plain data only, so Lune tests load it without Roblox. Placeholders use
	{name} and are filled by the client or server at the existing call sites.
--]]

local TextData = {}

TextData.Rule = {
	MaxLine = 72,
}

TextData.Loading = {
	Title = "MERIDIAN",
	Serial = "NOCTURNE",
	Tagline = "HARBOR LINE  ·  21:07",
	Numerals = { "XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI" },
	-- The fourth wall panel. Two lines type in, then the reader line once only.
	FourthWall = {
		"The Fourth Wall has your ticket.",
		"The Fourth Wall says: She counted the windows.",
		"The Fourth Wall says: The reader is at the glass.",
	},
	Phase = {
		Loading = "LOADING THE WORLD LINE",
		Watchers = "WAKING THE WATCHERS",
		Bearers = "SEATING THE BEARERS",
		Opening = "OPENING THE LINE",
		Ready = "READY",
	},
	Lines = {
		"She counted the windows. The train counted back.",
		"The harbour burns gold until the debt comes due.",
		"Marlow Street keeps its clock running backwards.",
		"Three stayed lit. The rest were paid for.",
		"The last train leaves at 21:07. It always has.",
		"It went into the tunnel. It did not come out.",
	},
}

TextData.Menu = {
	Title = "MERIDIAN",
	Tagline = "HARBOR LINE  ·  21:07",
	Serial = "NOCTURNE",
	BoardHeader = "DEPARTURES  //  {station}  {time}",
	CloseGlyph = "X",
	Busy = "OPENING THE LINE",
	LineError = "The line stays shut. Try again.",
	Buttons = {
		Enter = "ENTER THE LINE",
		Continue = "CONTINUE",
		Ledger = "THE LEDGER",
		Settings = "SETTINGS",
	},
	Ledger = {
		Title = "THE LEDGER",
		Subtitle = "WHAT THE LINE REMEMBERS",
		Chapter = "CHAPTER",
		Checkpoint = "CHECKPOINT",
		Marks = "MARKS",
		Gifts = "GIFTS",
		Unlocked = "UNLOCKED",
		Saved = "LAST SAVED",
		NoGift = "No Gift yet.",
		None = "None",
		NotSaved = "Not yet written.",
		Close = "CLOSE",
	},
	Settings = {
		Title = "SETTINGS",
		Subtitle = "AUDIO + DISPLAY",
		Music = "Music volume",
		Effects = "Effects volume",
		ReduceMotion = "Reduce motion",
		CameraKick = "Camera kick",
		ShowHud = "Show HUD",
		Done = "DONE",
	},
	-- Gold bracketed system lines in the menu sky.
	SystemLines = {
		"The Constellations are watching.",
		"The Star Stream runs above the line.",
		"The Fourth Wall is still reading.",
	},
	Sign = { Name = "MARLOW STREET", Time = "21:07" },
	RouteBoard = {
		Title = "ROUTE BOARD",
		Rows = {
			"HARBOR LINE  21:07",
			"PIER NINE  DELAYED",
			"MARLOW STREET  THIS STOP",
		},
	},
	Quiet = {
		SaveFailed = "Progress is not being saved. The line still moves.",
		Saved = "Checkpoint saved. The line remembers.",
		TrialStart = "TRIAL ONE // NEXT STOP // your seat is marked.",
		TrialStartUnsaved = "TRIAL ONE // NEXT STOP // no pen, no record.",
		Resumed = "Back on the line. Your last checkpoint held.",
		Fresh = "The line starts again. It remembers you.",
	},
}

-- Cutscene copy: title cards, phone chapter, PA, gold window, sky, panel.
TextData.Cutscene = {
	Title = "MERIDIAN",
	Tagline = "HARBOR LINE  ·  21:07",
	Station = "MARLOW STREET",
	Clock = "21:07",
	PA = "This Line is closed. Your name is on the list.",
	Phone = {
		Header = "NOCTURNE",
		Chapter = "Chapter 1,173",
		Lines = {
			"She counted the windows. Three of them were gold.",
			"Three stayed lit when the others went dark.",
			"At 9:07 the train entered the tunnel.",
			"It did not come out. She is still counting.",
		},
		Byline = "the chapter closes",
	},
	Window = {
		Title = "TRIAL ONE",
		Subtitle = "NEXT STOP",
		Footer = "FREQUENCY 9",
		Line1 = "Four minutes. One car. Frequency 9 is listening.",
		Line2 = "Read it all. The gold is in the fine print.",
	},
	Sky = {
		"[The Constellations are watching]",
		"[Row upon row, they take their seats]",
		"[The harbour holds its breath]",
		"[The page turns. The ink is still wet.]",
	},
	Panel = {
		Stamp = "NOCTURNE",
		Caption = "CHAPTER 1,173 // THE NEXT STOP",
		Vote = "[ ] TRIAL ONE",
	},
}

TextData.Trial = {
	Title = "TRIAL ONE: NEXT STOP",
	Station = "Marlow Street",
	Kiosk = {
		Bandage = {
			name = "Tin Bandage",
			blurb = "Carried once. Tears open at a touch. Restores 30 health.",
		},
		IronBaton = {
			name = "Iron Baton",
			blurb = "Permanent. Every baton strike lands 5 harder.",
		},
	},
	Window = {
		Title = "TRIAL ONE: NEXT STOP",
		Grade = "F",
		Terms = "Stay standing until the train clears the tunnel.",
		Clock = "2:00",
		Purse = "150 Marks. Plus 25 if every Bearer still stands at the end.",
		Forfeit = "Lose your feet. The dark keeps your seat.",
		Pages = {
			{
				label = "PAGE 1 OF 2",
				rows = {
					{ label = "GRADE", value = "F" },
					{ label = "TERMS", value = "Stay standing until the train clears the tunnel." },
					{ label = "CLOCK", value = "2:00" },
					{ label = "PURSE", value = "150 Marks. Plus 25 if every Bearer still stands." },
					{ label = "FORFEIT", value = "Lose your feet. The dark keeps your seat." },
				},
			},
			{
				label = "PAGE 2 OF 2",
				rows = {
					{ label = "CLAUSE", value = "The dark thins where there is light." },
					{ label = "FLARES", value = "Three flares wait in the car. Light costs." },
					{ label = "CLOCK", value = "The clock is already running." },
				},
			},
		},
	},
	Clear = {
		Title = "TRIAL CLEARED",
		Line = "Next stop: Pier Nine. Keep your ticket.",
		PurseLine = "Paid in full: 150 Marks, and 25 for every Bearer standing.",
		FailTitle = "TRIAL FAILED",
		FailLine = "The dark keeps your seat.",
		FailSub = "The train slows. Marlow Street will take you back.",
		NextSealed = "The Long Platform waits behind the door.",
	},
	-- Search spots inside the car and the items they hold.
	Search = {
		Button = "SEARCH",
		Empty = "EMPTY",
		Rack = "LUGGAGE RACK",
		Seats = "UNDER THE SEATS",
		Cabinet = "CONDUCTOR'S CABINET",
		Bag = "FALLEN BAG",
		Hook = "Coupling Hook",
		Bandage = "Tin Bandage",
		Flares = "Two Flares",
		Marks = "Lost Fares",
	},
	PatronCall = {
		Title = "PATRON CALL",
		Sub = "Yours alone. No one else votes for your seat.",
		DeclineName = "No Patron",
		DeclineGift = "None.",
		DeclineTerm = "A free seat.",
		DeclineDebt = "None. You get 30 Marks now and keep full tips.",
		DeclineShort = "A free seat. 30 Marks. No debt at your back.",
		DeclineLine = "DECLINED. The window folds. 30 Marks are yours. Your seat is free.",
		AcceptLine = "PATRON ACCEPTED.",
		AcceptCard = "PATRON: {name}. Your Debt stays hidden.",
		Exchange = {
			Offer = "PATRON: Take my seat. I will keep you standing.",
			Refuse = "YOU: No. I stand on my own fare.",
			Withdraw = "PATRON: I withdraw. Keep the light I lent you.",
		},
		RewardLine = "+30 MARKS  //  No Patron. No debt. Your seat.",
		WatchLine = "Marked. {name} watches.",
	},
	Patrons = {
		{
			id = "lamplighter",
			name = "The Lamplighter of the Ninth Pier",
			gift = "Lamp: 20 seconds. Silt near it slows and takes more damage.",
			term = "Keep the others on their feet. A lamp needs a wick.",
			debt = "???",
		},
		{
			id = "tallyman",
			name = "The Tallyman of the Lower Ledger",
			gift = "Bottom Line: 15 seconds of 5 Marks per kill.",
			term = "Count everything. Waste nothing. I always take my cut.",
			debt = "???",
		},
		{
			id = "moth",
			name = "The Gilded Moth",
			gift = "Encore: 10 seconds of faster swings and 5 Marks per kill.",
			term = "Do it where everyone can see. I like a bright stage.",
			debt = "???",
		},
	},
	-- Short lines for the tactical toast strip under the HUD.
	Lines = {
		Arrived = "The tunnel. 40 Marks. The doors hold shut.",
		Wave1 = "Wave 1. Moths at the vents. Eyes in the dark.",
		Wave2 = "Wave 2. Silt seeps under the doors.",
		Wave3 = "Wave 3. The lamps gutter. A heavy step at the door.",
		Wave4 = "Wave 4. Last push. Hold the car to the end.",
		FinalWarning = "30 seconds left. Hold the car. Stay standing.",
		WaveClear = "Wave clear. The line writes it down.",
		Clear = "Trial cleared. 150 Marks, plus 25 for the team.",
		Fail = "Your feet gave. The dark keeps your seat.",
		Fall = "You went over the platform edge.",
		NoFlares = "No flares left. The dark steps closer.",
		NoBandage = "No Tin Bandage in your pocket.",
		FullHealth = "Health is full. Nothing to mend.",
		Stun = "Flare out. Moths and Silt stagger for 3 seconds.",
		BuyBandage = "Tin Bandage bought. Once this trial, restores 30 health.",
		BuyBaton = "Iron Baton bought. Your baton now hits for 15.",
		NotEnoughMarks = "The ledger says no. Not enough Marks.",
		AlreadyOwned = "Already in your bag.",
		Decline = "Patron declined. 30 Marks stay in your hand.",
		Accept = "Patron accepted. The Mark is set.",
		Retry = "Back in the car. The clock resets.",
		NothingNear = "Nothing in reach. Search the rack, seats, cabinet or bag.",
		AlreadySearched = "That spot is already empty.",
		FoundHook = "Coupling Hook found. Your strikes land 13.",
		FoundBandage = "Tin Bandage found under the seat.",
		FoundFlares = "Two flares found in the fallen bag.",
		FoundMarks = "30 Marks found in the conductor's cabinet.",
		-- Proposed low health warning. Not wired today: the HP bar only turns red.
		LowHealth = "One more hit. The dark is at your back.",
	},
	-- HUD labels and templates read by TrialHud.
	Hud = {
		Hp = "HP {value}",
		Wave = "WAVE {wave}/{total}",
		Marks = "MARKS {marks}",
		Flares = "FLARE {flares}",
		Bandage = "BANDAGE {bandage}",
		KioskTitle = "CONDUCTOR'S CABINET // NEXT STOP",
		KioskRow = "{name}  {price} Marks",
		Buy = "BUY {price}",
		Owned = "OWNED",
		Back = "BACK",
		Baton = "BATON",
		Kiosk = "KIOSK",
		Search = "SEARCH",
		Accept = "ACCEPT",
		Decline = "DECLINE",
		RideAgain = "RIDE AGAIN",
		Retry = "RETRY",
		Return = "RETURN TO MARLOW STREET",
		StepThrough = "STEP THROUGH",
		Pause = "II",
		Paused = "PAUSED",
		PauseLine = "The line holds its breath. Your seat waits.",
		Resume = "RESUME",
		BestTime = "BEST TIME  {time}",
		ReadWindow = "READ WINDOW",
		FoldWindow = "FOLD WINDOW",
		PatronHeading = "PATRON CALL  //  {sub}",
		PatronTerms = "{term}\nGift: {gift}  Debt: {debt}",
		DeclineCardName = "{name}  +{marks} Marks",
		DeclineCardLine = "{term} {short}",
		ClearGain = "+{gain} MARKS  (150 purse + 25 team bonus)",
		ClearGainSolo = "+{gain} MARKS  (150 purse, no team bonus)",
	},
	-- Server toast templates read by TrialService.
	Service = {
		ClearToast = "Trial cleared. +{reward} Marks.",
		BandageUsed = "Tin Bandage used. +{healed} health.",
		BuySaveSuffix = " (Save failed.)",
	},
}

TextData.TrialTwo = {
	Title = "TRIAL TWO: THE LONG PLATFORM",
	Station = "The Long Platform",
	-- Lettering for the platform's own kiosk sign and bay name board.
	Signs = {
		Line = "HARBOR LINE",
		Station = "THE LONG PLATFORM",
		Kiosk = "KIOSK",
	},
	Kiosk = {
		Bandage = {
			name = "Tin Bandage",
			blurb = "Carried once. Tears open at a touch. Restores 30 health.",
		},
		IronBaton = {
			name = "Iron Baton",
			blurb = "Permanent. Every baton strike lands 5 harder.",
		},
		SignalFlare = {
			name = "Brass Flare",
			blurb = "Permanent. One extra flare waits for you each trial.",
		},
	},
	Window = {
		Title = "TRIAL TWO: THE LONG PLATFORM",
		Grade = "F",
		Terms = "Stay standing until the Watchers finish the count.",
		Clock = "4:30",
		Purse = "200 Marks. Plus 40 if every Bearer still stands at the end.",
		Forfeit = "Lose your feet. The count closes over you.",
		Pages = {
			{
				label = "PAGE 1 OF 2",
				rows = {
					{ label = "GRADE", value = "F" },
					{ label = "TERMS", value = "Stay standing until the Watchers finish the count." },
					{ label = "CLOCK", value = "4:30" },
					{ label = "PURSE", value = "200 Marks. Plus 40 if every Bearer still stands." },
					{ label = "FORFEIT", value = "Lose your feet. The count closes over you." },
				},
			},
			{
				label = "PAGE 2 OF 2",
				rows = {
					{ label = "CLAUSE", value = "The clay comes slower. It hits harder. Watch the brow." },
					{ label = "FLARES", value = "Three flares wait in the rear cupboard. Light costs." },
					{ label = "CLOCK", value = "The clock is already running." },
				},
			},
		},
	},
	Clear = {
		Title = "TRIAL CLEARED",
		Line = "The Long Platform holds. The count is read.",
		PurseLine = "Paid in full: 200 Marks, and 40 for every Bearer standing.",
		FailTitle = "TRIAL FAILED",
		FailLine = "The count closes over you.",
		FailSub = "Walk back to the platform. The line will wait.",
		NextSealed = "The count ends here. For now.",
	},
	PatronCall = {
		Title = "PATRON CALL",
		Sub = "The Long Platform keeps its own ledger.",
		DeclineName = "No Patron",
		DeclineGift = "None.",
		DeclineTerm = "A free seat.",
		DeclineDebt = "20 Marks for the empty seat. No Mark. Full flares.",
		DeclineShort = "A free seat. 20 Marks. No debt at your back.",
		DeclineLine = "DECLINED. The window folds. 20 Marks stay in the ledger.",
		AcceptLine = "PATRON ACCEPTED.",
		AcceptCard = "PATRON: {name}. 50 Marks. One flare.",
		Exchange = {
			Offer = "PATRON: Take my Mark. 50 Marks now, one flare later.",
			Refuse = "YOU: No. I pay the 20 and keep my flares.",
			Withdraw = "PATRON: I withdraw. The ledger keeps its count.",
		},
		RewardLine = "-20 MARKS  //  No Patron. The seat stays yours.",
		WatchLine = "Marked. {name} watches.",
	},
	Patrons = TextData.Trial.Patrons,
	Lines = {
		Arrived = "The Long Platform. 60 Marks. The Watchers have counted you.",
		Wave1 = "Wave 1. Silt at the door. Something heavier behind them.",
		Wave2 = "Wave 2. The long platform sends more from the dark.",
		Wave3 = "Wave 3. Loam drags its feet. The brow burns before it strikes.",
		Wave4 = "Wave 4. The count closes. Hold your feet.",
		FinalWarning = "30 seconds left. No new Silt. Stay on your feet.",
		WaveClear = "Wave clear. The line writes it down.",
		Clear = "Trial cleared. 200 Marks, plus 40 for the team.",
		Fail = "Your feet gave. The count closes over you.",
		Fall = "You went over the platform edge.",
		NoFlares = "No flares left. The dark steps closer.",
		NoBandage = "No Tin Bandage in your pocket.",
		FullHealth = "Health is full. Nothing to mend.",
		Stun = "Flare out. Silt and Loam stagger for 3 seconds.",
		BuyBandage = "Tin Bandage bought. Once this trial, restores 30 health.",
		BuyBaton = "Iron Baton bought. Your baton now hits for 15.",
		BuySignal = "Brass Flare bought. One extra flare waits for you.",
		NotEnoughMarks = "The ledger says no. Not enough Marks.",
		AlreadyOwned = "Already in your bag.",
		Decline = "Patron declined. 20 Marks stay in the ledger.",
		Accept = "Patron accepted. 50 Marks are yours.",
		Retry = "Back on the long platform. The clock resets.",
	},
	Hud = {
		Hp = "HP {value}",
		Wave = "WAVE {wave}/{total}",
		Marks = "MARKS {marks}",
		Flares = "FLARE {flares}",
		Bandage = "BANDAGE {bandage}",
		KioskTitle = "KIOSK // THE LONG PLATFORM",
		KioskRow = "{name}  {price} Marks",
		Buy = "BUY {price}",
		Owned = "OWNED",
		Back = "BACK",
		Baton = "BATON",
		Kiosk = "KIOSK",
		Accept = "ACCEPT",
		Decline = "DECLINE",
		Retry = "RETRY",
		Return = "RETURN TO THE PLATFORM",
		StepThrough = "STEP THROUGH",
		Pause = "II",
		Paused = "PAUSED",
		PauseLine = "The line holds its breath. Your seat waits.",
		Resume = "RESUME",
		BestTime = "BEST TIME  {time}",
		ReadWindow = "READ WINDOW",
		FoldWindow = "FOLD WINDOW",
		PatronHeading = "PATRON CALL  //  {sub}",
		PatronTerms = "{term}\nGift: {gift}  Debt: {debt}",
		DeclineCardName = "{name}  -{cost} Marks",
		DeclineCardLine = "A free seat. {cost} Marks. No debt at your back.",
		ClearGain = "+{gain} MARKS  (200 purse + 40 team bonus)",
	},
	Service = {
		ClearToast = "Trial cleared. +{reward} Marks.",
		BandageUsed = "Tin Bandage used. +{healed} health.",
		BuySaveSuffix = " (Save failed.)",
	},
}

-- The platform hub: record board, sealed doors and the return beats.
TextData.Hub = {
	Board = {
		Title = "THE RECORD",
		TrialOne = "TRIAL ONE: NEXT STOP",
		TrialTwo = "TRIAL TWO: THE LONG PLATFORM",
		Cleared = "CLEARED {count} TIMES",
		NotCleared = "NOT YET CLEARED",
		Locked = "SEALED BEHIND TRIAL ONE",
		Best = "BEST TIME  {time}",
		NoBest = "NO BEST TIME",
		Patron = "CARRIED BACK BY A PATRON  {count}",
		NoPatron = "NOT CARRIED BACK YET",
	},
	-- Two sealed doors past Trial Two. One line each, no promise and no date.
	Doors = {
		"The next platform is already counting its passengers.",
		"The dark keeps a seat warm for the rest of the line.",
	},
	Keeper = {
		Fail = "The purse still holds {marks} Marks. The counter is still open.",
	},
	PlatformLine = "The platform holds you. The next trial is not open.",
}

-- HUD, guide, settings and save prompts read by UIController.
TextData.Ui = {
	ServerChip = "SERVER v{version}",
	DataLoading = "DATA: --",
	PingNone = "PING --",
	PingMs = "PING {ms}ms",
	PhaseIdle = "IDLE",
	TimerZero = "0:00",
	Round = "ROUND {round}",
	SettingsButton = "SETTINGS  [P]",
	GuideOnline = "GUIDE-01 // ONLINE",
	GuideWarming = "Systems warming up. Stand by.",
	GuideReady = "Link stable. Server v{version} ready.",
	GuideSessionOnly = "Saved for this session only.",
	GuideSaved = "Setting saved.",
	GuideSaveFailed = "Could not save that setting. Try again.",
	GuideLoadFailed = "Could not load your profile. Try rejoin.",
	GuideNoApi = "Progress will not save this session. Enable API access in Studio.",
	DataMemory = "DATA: MEMORY ONLY",
	DataSaved = "DATA: SAVED",
	SessionStart = "Session started. Server v{version}. Awaiting rules.",
	SettingsTitle = "SETTINGS",
	SettingsSubtitle = "AUDIO + DISPLAY",
	SectionAudio = "AUDIO",
	SectionDisplay = "DISPLAY",
	SectionActions = "ACTIONS",
	ResetDefaults = "RESET DEFAULTS",
	DefaultsRestored = "Defaults restored",
	Done = "DONE",
	CloseGlyph = "X",
}

-- Save labels shown in the Ledger panel. Kept stable for existing saves.
TextData.Progress = {
	Chapter1 = "Trial One: Next Stop",
	Chapter2 = "Pier Nine",
	Station1 = "Marlow Street",
	Station2 = "Pier Nine",
	UnknownChapter = "Unknown chapter",
	NotStarted = "Not started",
	SavedStop = "Saved stop",
	BeatAfterCutscene = "Trial One: Next Stop",
	BeatWave1 = "Trial One: Wave 1",
	BeatWave2 = "Trial One: Wave 2",
	BeatWave3 = "Trial One: Wave 3",
	BeatTrialClear = "Trial One cleared",
	BeatTrialTwoClear = "Trial Two cleared",
	BeatHubEnter = "Pier Nine hub",
}

return TextData
