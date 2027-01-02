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
	-- Round 108: the Signal panel. Two lines type in, then the Watchers line once
	-- only. Meridian's own voice; no borrowed names.
	Signal = {
		"THE LINE IS LISTENING.",
		"THE SIGNAL SAYS: SHE COUNTED THE WINDOWS.",
		"THE WATCHERS HAVE TAKEN THEIR SEATS.",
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
		-- Round 121 ST-01: hub kiosk Stats panel.
		Kiosk = "KIOSK",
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
		EffectsQuality = "Effects quality",
		QualityLow = "LOW",
		QualityMedium = "MEDIUM",
		QualityHigh = "HIGH",
		Done = "DONE",
	},
	-- Gold bracketed system lines in the menu sky.
	SystemLines = {
		"The Watchers are watching.",
		"The Signal runs above the line.",
		"The Signal is still listening.",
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
		Line1 = "Ninety seconds. One car. Frequency 9 is listening.",
		Line2 = "Read it all. The gold is in the fine print.",
	},
	Sky = {
		"[The Watchers are watching]",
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
		Clock = "1:30",
		Purse = "120 Marks. Plus 25 if every Bearer still stands at the end.",
		Forfeit = "Lose your feet. The dark keeps your seat.",
		Pages = {
			{
				label = "PAGE 1 OF 2",
				rows = {
					{ label = "GRADE", value = "F" },
					{ label = "TERMS", value = "Stay standing until the train clears the tunnel." },
					{ label = "CLOCK", value = "1:30" },
					{ label = "PURSE", value = "120 Marks. Plus 25 if every Bearer still stands." },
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
		Line = "KEEPER: Ticket kept. Pier Nine is your next stop.",
		PurseLine = "Paid in full: 120 Marks, and 25 for every Bearer standing.",
		FailTitle = "TRIAL FAILED",
		FailLine = "The dark keeps your seat.",
		FailSub = "The train slows. Marlow Street will take you back.",
		NextSealed = "The Long Platform waits behind the door.",
		FailReach = "You reached wave {wave} of {total}.",
		-- Round 8 aftermath beat: clear gives Marks and a Gift, the Watchers
		-- notice and one Patron reacts. Shown once (first clear of the trial).
		AftermathTitle = "THE WATCHERS NOTICE",
		AftermathLine = "Marks +{gain}. Gift: {gift}. {name} turns an eye to your seat.",
		-- Round 25: one gold line under the notice, like the fail card reach line.
		AftermathNotice = "The clear is in the ledger. Your best time is on the record board.",
		AftermathSkip = "CLICK TO SKIP",
		-- Round 18 reward aftermath, second clean clear of the trial: one Patron
		-- notices and offers a sponsorship. One line of voice, one choice.
		AftermathPatronTitle = "A PATRON NOTICES",
		AftermathPatronName = "THE LAMPLIGHTER OF THE NINTH PIER",
		AftermathPatronLine = "PATRON: Twice you came back. I will keep a lamp lit at your seat.",
		AftermathNote = "ACCEPT: +20 MARKS AND A PATRON MARK. DECLINE: +5 MARKS AND NO MARK.",
		AftermathAccept = "ACCEPT  +20 MARKS",
		AftermathDecline = "DECLINE  +5 MARKS",
		AftermathAcceptLine = "ACCEPTED. The Lamplighter signs your seat. +{gain} Marks. Mark set.",
		AftermathDeclineLine = "DECLINED. You keep your own light. +{gain} Marks. No Patron mark.",
		-- Round 19 reward aftermath, third clean clear of the trial: a second
		-- Patron counts. One card, no choice, flat Marks. No new currency.
		AftermathFavorTitle = "A SECOND PATRON COUNTS",
		AftermathFavorName = "THE TALLYMAN OF THE LOWER LEDGER",
		AftermathFavorLine = "PATRON: Three clean clears. I add 10 Marks to your seat.",
		AftermathFavorNote = "NO CHOICE. THE TALLYMAN ADDS {gain} MARKS.",
		-- Round 20: the fourth clear answers the third. One card either way.
		AftermathCarryTitle = "THE LAMPLIGHTER ANSWERS",
		AftermathCarryName = "THE LAMPLIGHTER OF THE NINTH PIER",
		AftermathCarryLine = "PATRON: The Tallyman counted. I carry your next fall myself.",
		AftermathCarryNote = "NO CHOICE. ONE TRIAL TWO FALL CARRIED AT NO COST.",
		AftermathLedgerTitle = "THE LEDGER CLOSES",
		AftermathLedgerName = "THE TALLYMAN OF THE LOWER LEDGER",
		AftermathLedgerLine = "PATRON: No mark on your seat. I close the count with 5 Marks.",
		AftermathLedgerNote = "NO CHOICE. THE LEDGER CLOSES WITH {gain} MARKS.",
		-- Round 27: the fifth clear closes the count. One card, no choice, flat
		-- Marks. The voice line reads the saved carried fall count, and the note
		-- is the card's gold line, like the notice card.
		AftermathCloseTitle = "THE LINE CLOSES THE COUNT",
		AftermathCloseName = "THE TALLYMAN OF THE LOWER LEDGER",
		AftermathCloseLine = "PATRON: The book is closed. {gain} Marks to the seat.",
		AftermathCloseLinePlain = "No fall was carried. The book is closed. {gain} Marks to the seat.",
		AftermathCloseNote = "NO CHOICE. THE TALLYMAN CLOSES THE COUNT WITH {gain} MARKS.",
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
		Busy = "Every room is live. Wait for one to clear.",
		Arrived = "The tunnel. 40 Marks. The doors hold shut.",
		Wave1 = "Wave 1. Moths at the vents. Eyes in the dark.",
		Wave2 = "Wave 2. Silt seeps under the doors.",
		Wave3 = "Wave 3. The lamps gutter. A heavy step at the door.",
		Wave4 = "Wave 4. Last push. Hold the car to the end.",
		FinalWarning = "20 seconds left. Hold the car. Stay standing.",
		WaveClear = "Wave clear. The line writes it down.",
		Clear = "Trial cleared. 120 Marks, plus 25 for the team.",
		Fail = "Your feet gave. The dark keeps your seat.",
		Fall = "You went over the platform edge.",
		NoFlares = "No flares left. The dark steps closer.",
		NoBandage = "No Tin Bandage in your pocket.",
		FullHealth = "Health is full. Nothing to mend.",
		Stun = "Flare out. Moths and Silt stagger for 3 seconds.",
		-- Round 130: telegraph for the dodge fatigue rule.
		Winded = "Winded. Dodges recover slower until you rest.",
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
		-- Round 48: touch dodge button label.
		Dodge = "DODGE",
		-- Pack (inventory) panel, desktop key hints and touch pack button.
		Pack = "PACK",
		InventoryTitle = "PACK // WHAT YOU CARRY",
		InventoryUse = "USE",
		InventoryUseBandage = "USE BANDAGE",
		InventoryUseFlare = "USE FLARE",
		InventoryClose = "CLOSE",
		InvBandageRow = "Tin Bandage  x{count}  -  heals 30",
		InvFlaresRow = "Flares  x{count}  -  stuns the dark for 3 s",
		InvHookRow = "Coupling Hook  -  13 damage",
		InvIronRow = "Iron Baton  -  15 damage",
		InvSignalRow = "Signal Flare  -  lights the Long Platform",
		InvMarksRow = "Marks  {marks}  -  spend at the kiosk",
		KeyHints = "LMB/F Swing Q Dodge G Flare B Heal E Search C Pack R Gift K Kiosk T Talk",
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
		ClearGain = "+{gain} MARKS  (120 purse + 25 team bonus)",
		ClearGainSolo = "+{gain} MARKS  (120 purse, no team bonus)",
		ClearGainLate = "+0 MARKS  (joined late, no purse)",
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
	-- Round 19: the kiosk Brass Flare purchase gets one short card.
	-- Round 28: the card had no voice and its note repeated its line. Now the
	-- Keeper speaks and the note is the card's gold line.
	KioskMoment = {
		FlareTitle = "BRASS FLARE",
		FlareLine = "KEEPER: One flare kept in your coat for the next dark walk.",
		FlareNote = "The brass is yours now. One more flare at every dark walk.",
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
		-- Round 49: the trial is the escape across the outer span; the title and
		-- the save keys stay as they are. Page 2 gains the span clause.
		Terms = "Cross the outer span and hold until the count ends.",
		Clock = "4:30",
		Purse = "200 Marks. Plus 40 if every Bearer still stands at the end.",
		Forfeit = "Lose your feet. The count closes over you.",
		Pages = {
			{
				label = "PAGE 1 OF 2",
				rows = {
					{ label = "GRADE", value = "F" },
					{ label = "TERMS", value = "Cross the outer span and hold until the count ends." },
					{ label = "CLOCK", value = "4:30" },
					{ label = "PURSE", value = "200 Marks. Plus 40 if every Bearer still stands." },
					{ label = "FORFEIT", value = "Lose your feet. The count closes over you." },
				},
			},
			{
				label = "PAGE 2 OF 2",
				rows = {
					{ label = "CLAUSE", value = "The clay comes slower. It hits harder. Watch the brow." },
					{ label = "SPAN", value = "Alone, one flare. No flare: 20 Marks at clear." },
					{ label = "FLARES", value = "Three to start. A Brass Flare adds one more." },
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
		-- Round 26: the Trial Two fail card had no reach line, and the shared
		-- fail card asks for one, so a fail here showed nothing. One gold line
		-- now says how far the count got, the same shape as the Trial One line
		-- and short enough for a narrow portrait card on one line.
		FailReach = "The count stopped at wave {wave} of {total}.",
		NextSealed = "The count ends here. For now.",
		AftermathSkip = "CLICK TO SKIP",
	},
	-- Round 49: Even Span and hidden trial copy. The span rule and the Warden
	-- are built in later pieces; the words ship first. The Warden nameplate is
	-- Hidden.Warden, used in the banner title and the Wave 3 line.
	Span = {
		Even = "SPAN 2/2. THE COUNT HOLDS.",
		Odd = "SPAN 1/2. ONE FLARE LIGHTS TWO.",
		FlareSpent = "FLARE SPENT. THE SPAN HOLDS TWO.",
		Toll = "TOLL LIGHTS TWO. 20 MARKS AT CLEAR.",
	},
	Hidden = {
		Title = "HIDDEN TRIAL // THE WARDEN BELOW",
		Line = "The deck is gone. Cut the core. Climb back to the line.",
		Warden = "THE WARDEN",
		CoreCut = "Core cut. One flare returns to every coat.",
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
		-- Round 19: the Trial Two Patron choice lands on one card each way.
		AcceptBeatTitle = "PATRON ACCEPTED",
		AcceptBeatLine = "50 Marks are yours. One flare waits for the next run.",
		AcceptBeatNote = "Marked. {name} watches.",
		DeclineBeatTitle = "PATRON DECLINED",
		DeclineBeatLine = "20 Marks stay in the ledger. No Mark. Your flares stay full.",
		DeclineBeatNote = "The window folds. Your seat stays yours.",
		-- Round 53: a Bearer who joined late earns no purse, so the clear card
		-- offers no Patron Call and shows this line in its place.
		LateLine = "No Patron Call. Joined late, no purse.",
	},
	Patrons = TextData.Trial.Patrons,
	Lines = {
		Arrived = "The Long Platform. 60 Marks. The Watchers have counted you.",
		Wave1 = "Wave 1. Silt at the door. Something heavier behind them.",
		Wave2 = "Wave 2. The outer span breaks. Cross on the light.",
		Wave3 = "Wave 3. The Warden wears the brow. Cut the core.",
		Wave4 = "Wave 4. The count closes. Hold your feet.",
		FinalWarning = "30 seconds left. No new Silt. Stay on your feet.",
		WaveClear = "Wave clear. The line writes it down.",
		Clear = "Trial cleared. 200 Marks, plus 40 for the team.",
		Fail = "Your feet gave. The count closes over you.",
		Fall = "You went over the platform edge.",
		Fire = "The fire takes the car.",
		RunStart = "The platform burns. Run for the front door.",
		NoFlares = "No flares left. The dark steps closer.",
		NoBandage = "No Tin Bandage in your pocket.",
		FullHealth = "Health is full. Nothing to mend.",
		Stun = "Flare out. Silt and Loam stagger for 3 seconds.",
		-- Round 130: telegraph for the dodge fatigue rule.
		Winded = "Winded. Dodges recover slower until you rest.",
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
		-- Round 135: exit gate tell on the HUD and world sign.
		DoorLeft = "EXIT: {left} GROUPS LEFT",
		DoorLeftOne = "EXIT: 1 GROUP LEFT",
		DoorOpen = "EXIT OPEN",
		Marks = "MARKS {marks}",
		Flares = "FLARE {flares}",
		Bandage = "BANDAGE {bandage}",
		-- Round 48: touch dodge button label.
		Dodge = "DODGE",
		-- Pack (inventory) panel, desktop key hints and touch pack button.
		Pack = "PACK",
		InventoryTitle = "PACK // WHAT YOU CARRY",
		InventoryUse = "USE",
		InventoryUseBandage = "USE BANDAGE",
		InventoryUseFlare = "USE FLARE",
		InventoryClose = "CLOSE",
		InvBandageRow = "Tin Bandage  x{count}  -  heals 30",
		InvFlaresRow = "Flares  x{count}  -  stuns the dark for 3 s",
		InvHookRow = "Coupling Hook  -  13 damage",
		InvIronRow = "Iron Baton  -  15 damage",
		InvSignalRow = "Signal Flare  -  lights the Long Platform",
		InvMarksRow = "Marks  {marks}  -  spend at the kiosk",
		KeyHints = "LMB/F Swing Q Dodge G Flare B Heal E Search C Pack R Gift K Kiosk T Talk",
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
		ClearGainLate = "+0 MARKS  (joined late, no purse)",
		-- Round 49: the clear-card gain line when Toll paid the span fare
		-- (20 Marks at clear). A fare, not a penalty. Filled line at 220 / 20:
		-- "+220 MARKS  (200 purse + 40 team, 20 fare)", 42 chars, 281 px in
		-- Roboto Mono 14 (the plain gain line is 261 px).
		ClearGainToll = "+{gain} MARKS  (200 purse + 40 team, {toll} fare)",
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
		TrialThree = "TRIAL THREE: THE LAMP FLOOR",
		Cleared = "CLEARED {count} TIMES",
		ClearedOne = "CLEARED 1 TIME",
		NotCleared = "NOT YET CLEARED",
		Locked = "SEALED BEHIND TRIAL ONE",
		LockedThree = "CLEAR BOTH LINES FIRST",
		Best = "BEST TIME  {time}",
		NoBest = "NO BEST TIME",
		-- Round 20: the Marks sit in their own place on the record board.
		Marks = "MARKS  {marks}",
		Patron = "CARRIED BACK BY A PATRON  {count}",
		NoPatron = "NOT CARRIED BACK YET",
		PatronMark = "PATRON MARK  //  {name}",
		NoPatronMark = "PATRON MARK  //  NONE",
	},
	-- Two sealed doors past Trial Two. One line each, no promise and no date.
	Doors = {
		"The next platform is already counting its passengers.",
		"The dark keeps a seat warm for the rest of the line.",
	},
	DoorOpen = "OPEN",
	Keeper = {
		Fail = "The purse still holds {marks} Marks. The counter is still open.",
	},
	PlatformLine = "The platform holds you. The next trial is not open.",
	-- Round 125 WLD-01: Pier Nine hub interactables.
	HubTitle = "PIER NINE",
	HubSubtitle = "WAITING HALL  //  HARBOR LINE",
	Buttons = {
		Hub = "PIER NINE",
	},
	Tabs = {
		Kiosk = "KIOSK",
		Board = "TRIALS",
		Shrines = "SHRINES",
		Bench = "BENCH",
		Retrace = "RETRACE",
	},
	Hint = "ARROWS / D-PAD: MOVE  //  ENTER / A: OPEN  //  ESC / B: CLOSE",
	HintTouch = "TAP A STATION  //  TAP X TO CLOSE",
	ShortNames = {
		trialOne = "TRIAL ONE",
		trialTwo = "TRIAL TWO",
		trialThree = "TRIAL THREE",
	},
	BoardPanel = {
		Title = "TRIAL BOARD",
		Subtitle = "PICK A LINE  //  THE SERVER OPENS THE DOORS",
		Start = "START",
		Locked = "SEALED",
		Clears = "{count} CLEARS",
		ClearsOne = "1 CLEAR",
		ClearsNone = "0 CLEARS",
		Best = "BEST {time}",
		BestNone = "NO CLEAR YET",
		LockedTwo = "Clear Trial One first.",
		LockedThree = "Clear Trials One and Two first.",
		SealedThree = "The Lamp Floor is not open yet.",
		StartFailed = "The line stays shut. Try again.",
		Starting = "THE DOORS OPEN. THE LINE IS MOVING.",
		Busy = "Every room is live. Wait for one to clear.",
		PickHint = "Pick a trial, then press START.",
	},
	Shrines = {
		Title = "SHRINES",
		Subtitle = "PICK A PATRON  //  FREE TO CHANGE IN THE HUB",
		Pick = "PICK",
		Picked = "CHOSEN",
		None = "NO PATRON CHOSEN",
		Active = "ACTIVE // {name}",
		Saved = "Patron saved: {name}.",
		Failed = "Could not save that Patron. Try again.",
		TrialLocked = "Patron can only change in the hub.",
		Lines = {
			lamplighter = "Keep one small flame between the dark and the next breath.",
			tallyman = "Every debt is written. Every line is paid.",
			moth = "The light remembers what the wing forgets.",
		},
	},
	Bench = {
		Title = "THE BENCH",
		Subtitle = "WHAT YOU CARRY  //  WHAT THE LINE KEEPS",
		Marks = "MARKS",
		Clears = "TOTAL CLEARS",
		Carried = "CARRIED BACK",
		LastResult = "LAST RETURN",
		PatronPick = "PATRON PICK",
		Upgrades = "UPGRADES",
		NoneYet = "No save yet. The bench is cold.",
		ResultClear = "CLEAR",
		ResultFail = "FAIL",
		ResultNone = "NONE",
		TrialLine = "{clears} clears  //  best {best}",
		UpgradeLine = "HP +{health}  WALK +{speed}  RECOVERY +{recovery}",
	},
	Retrace = {
		Title = "RETRACE BOOTH",
		Subtitle = "THE SHUTTER REMEMBERS YOUR CLEARS",
		Empty = "The shutter has nothing to show yet. Clear a trial to raise it.",
		Clears = "CLEARED {count} TIMES  //  BEST {best}",
		ClearsOne = "CLEARED 1 TIME  //  BEST {best}",
		Patron = "PATRON PLEDGED: {name}",
		NoPatron = "NO PATRON PLEDGED",
		ConductorBeat = "THE CONDUCTOR FELL. THE LINE RUNS QUIET.",
		Note = "READ FROM YOUR SAVE: CLEAR COUNT, BEST TIME, PATRON.",
	},
	Kiosk = {
		Title = "THE KIOSK",
		Subtitle = "MARKS BUY UPGRADES  //  PATRON AND GIFT",
		Open = "OPEN THE MARKS SHOP",
	},
	Watcher = {
		Label = "THE WATCHERS",
	},
}

-- HUD, guide, settings and save prompts read by UIController.
-- Round 121 ST-01: hub Stats panel and trial stat readout.
TextData.Stats = {
	Title = "STATS",
	Subtitle = "MARKS BUY UPGRADES  //  PATRON AND GIFT",
	Health = "HEALTH",
	Speed = "SPEED",
	Recovery = "RECOVERY",
	Marks = "MARKS {marks}",
	HealthNow = "MAX HP {value}",
	HealthNext = "MAX HP {from} > {to}",
	SpeedNow = "WALK {value}",
	SpeedNext = "WALK {from} > {to}",
	RecoveryNow = "DODGE {dodge}s  BANDAGE {band}s",
	RecoveryNext = "DODGE {dodgeFrom} > {dodgeTo}s  BANDAGE {bandFrom} > {bandTo}s",
	Buy = "BUY {cost}",
	Confirm = "CONFIRM {cost}",
	Max = "MAX",
	Full = "HIGHEST STEP",
	NotEnough = "Not enough Marks.",
	Highest = "Highest step.",
	Close = "X",
	HudLine = "HP {hp}/{max}  WALK {walk}  DODGE {dodge}s  BAND {band}s",
}

-- Round 122 GFT-01: hub Patron picker, gift slot, gift button and refusals.
TextData.Gift = {
	PickLabel = "PATRON",
	SlotLabel = "GIFT SLOT",
	PickNone = "No Patron picked. No active gift; play normally.",
	CostLine = "{cost} Charge  //  {cooldown}s cooldown",
	PassiveCost = "Passive  //  no Charge cost",
	PickSaved = "Patron saved: {name}.",
	PickCleared = "Patron pick cleared. No active gift.",
	PickTrial = "Patron can only change in the hub.",
	PickFailed = "Could not save that Patron. Try again.",
	RefusePatron = "No Patron picked. Choose one at the hub kiosk.",
	RefuseGift = "No active gift equipped.",
	RefuseCooldown = "{name} is cooling down.",
	RefuseCharge = "{name} needs {cost} Charge.",
	RefuseUltUsed = "Last Train already left this run.",
	RefuseNoTarget = "No target in front to mark.",
	RefuseState = "Not now.",
	CastLine = "Lantern Ring planted. {cost} Charge spent. Ring holds {duration} s.",
	CastRedEntry = "Red Entry marks one target. {cost} Charge spent.",
	CastFalseLight = "False Light: decoy out for {duration} s. {cost} Charge spent.",
	CastLastTrain = "Last Train called. {cost} Charge spent.",
	WarmReturnLine = "Warm Return: ally healed +{healed} health.",
	PassiveCompoundTick = "Compound Interest: +{pct}% damage.",
	ActiveTag = "ACTIVE // {name}",
	PassiveTag = "PASSIVE // {name}",
	UltimateTag = "ULTIMATE // {name} // {cost}",
	Button = "GIFT",
	ButtonNone = "NONE",
	ButtonMeta = "{cost} {cooldown}s",
	ButtonCooling = "{cost} {left}s",
	ButtonUlt = "ULT 100",
	ButtonUltUsed = "USED",
	ControlsTitle = "CONTROLS",
	ControlsLine = "Gift: R / R3",
}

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
	SessionBannerLocked = "SAVE BLOCKED: progress kept this session only while retries run.",
	SessionBannerMemory = "SAVE UNAVAILABLE: progress kept this session only.",
	SessionBannerRetry = "SAVE FAILED: retrying. Progress kept this session only.",
	DataSaved = "DATA: SAVED",
	SessionStart = "Session started. Server v{version}. Awaiting rules.",
	SettingsTitle = "SETTINGS",
	SettingsSubtitle = "AUDIO + DISPLAY",
	SectionAudio = "AUDIO",
	SectionDisplay = "DISPLAY",
	SectionActions = "ACTIONS",
	SectionControls = "CONTROLS",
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
