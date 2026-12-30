extends RefCounted
## Plain-language instructions for every post: the goal, what to check, what each button
## does and when to press each decision. Every line here must match the game's real rules.
## Steps are [tool id, first day, text]; decisions are [decision id, text]; buttons are
## [name, first day, text]. "hints" tells the player where to look after a wrong call.

const GAMES := {
	"checkpoint": {
		"goal": "Check each traveller and let in only those whose papers and bags break no rule.",
		"steps": [
			["docs", 1, "Documents: is anything expired? Do names and numbers match?"],
			["face", 1, "Face: is the photo the same person?"],
			["ask", 2, "Question: does the birth date they say match the paper?"],
			["uv", 3, "UV Lamp: every seal must glow (8-point star)."],
			["scan", 4, "Bag Scan: no weapons, blades, explosives or drugs."],
		],
		"decide": [["approve", "Everything checks out."], ["deny", "You found even ONE problem."]],
		"buttons": [
			["Documents", 1, "Opens the papers they handed you."],
			["Face", 1, "Zooms in on their face to compare with the photo."],
			["Question", 1, "Ask name, birth date, purpose and bags."],
			["UV Lamp", 2, "Tests whether the seals are real."],
			["Bag Scan", 3, "X-rays their baggage."],
		],
		"tips": ["From day 2, a passport holder who is not from Meridia also needs an Entry Permit or Work Authorization. A passport alone is not enough.", "Being nervous is not a violation by itself."],
		"hints": {"expired": "Read the Expires line on every paper.", "photograph": "Use Face and compare it with the photo.", "mismatch": "Compare names and numbers across all papers.", "birth": "Use Question, then compare the date with the document.", "Permit": "A foreign passport needs a second paper.", "forged": "Use the UV Lamp and read the ministry's spelling.", "plate": "Compare the CCTV plate on your desk screen with the registration.", "baggage": "Use Bag Scan.", "suspended": "Check the banned country in the Guide."},
	},
	"border": {
		"goal": "Inspect each vehicle. Let honest ones cross and turn back any that break a rule.",
		"steps": [
			["docs", 1, "Papers: are licence and registration unexpired?"],
			["face", 1, "Face: is the licence photo the driver?"],
			["db", 2, "Database: plate, VIN and colour must all match."],
			["cargo", 3, "Open Cargo: anything not on the manifest?"],
			["weigh", 3, "Weigh: more than 60 kg over declared is a problem."],
			["k9", 4, "K9 or X-Ray: anything or anyone hidden?"],
			["uv", 4, "UV: the licence seal must react."],
		],
		"decide": [["clear", "Everything checks out."], ["refuse", "You found even ONE problem."]],
		"buttons": [
			["Papers", 1, "Licence, registration and cargo manifest."],
			["Face", 1, "Zooms in on the driver."],
			["Question", 1, "Ask the driver about the trip."],
			["Database", 2, "The official record of this vehicle."],
			["Open Cargo", 1, "Shows the load."],
			["Weigh", 3, "Measures the load."],
			["K9", 3, "Sniffer dog. Limited uses."],
			["X-Ray", 3, "Shows hidden spaces and people."],
			["UV", 4, "Tests the licence seal."],
			["Secondary", 1, "Full search that lists every problem. Only twice a shift, so save it."],
		],
		"tips": ["From day 5, refuse any plate on the watch list.", "A siren alone is not a violation."],
		"hints": {"licence expired": "Read the licence expiry in Papers.", "Registration expired": "Read the registration expiry in Papers.", "photo": "Use Face and compare with the licence photo.", "plate": "Use Database and compare both plates.", "VIN": "Use Database and compare both VINs.", "database lists": "Use Database and compare the colours.", "Contraband": "Use Open Cargo, K9 or X-Ray.", "heavier": "Use Weigh and compare with the manifest.", "compartment": "Use X-Ray or K9.", "forgery": "Use UV on the licence.", "concealed": "Use X-Ray or K9, or Weigh the load.", "watch list": "Compare the plate with today's watch list."},
	},
	"evac": {
		"goal": "Fill the buses with the right households. Seats and buses are limited.",
		"steps": [
			["check", 1, "Check: injured, sick or showing danger signs?"],
			["pass", 1, "Pass: correct zone? Photo matches? (use Face)"],
			["list", 1, "List: is every name on it?"],
		],
		"decide": [["refer", "They show today's danger sign."], ["deny", "Wrong zone, wrong photo or a name is missing."], ["board", "Priority household with enough seats, OR others if 2+ seats stay free after them."], ["hold", "Otherwise: they wait for a later bus."]],
		"buttons": [
			["Pass", 1, "The household's evacuation pass."],
			["List", 1, "Registered residents."],
			["Face", 1, "Zooms in on the holder."],
			["Check", 1, "Health check and priority status."],
			["Question", 1, "Ask them questions."],
			["Send Bus", 1, "Sends this bus and calls the next. Leaving with more than 3 empty seats costs points."],
		],
		"tips": ["Decide in this order: 1) danger sign: REFER. 2) bad papers: DENY. 3) priority: BOARD. 4) others: BOARD or HOLD by seats.", "If a priority household does not fit and you still have another bus, press Send Bus first, then BOARD."],
		"hints": {"photograph": "Use Face and compare with the pass photo.", "passenger list": "Compare every name on the pass with the List.", "zone": "Read the zone on the pass.", "medical transport": "Use Check and look for today's danger sign.", "priority": "Priority households always board if they fit.", "eligible": "Count the free seats: 2 must stay free after a normal household boards."},
	},
	"supply": {
		"goal": "A truck delivers goods. Check them, then ACCEPT a good delivery or REJECT a bad one.",
		"steps": [
			["manifest", 1, "Manifest: note the goods and the Quantity."],
			["count", 1, "Count: units on the table must equal the Quantity."],
			["labels", 1, "All Labels: no date before today."],
			["scanner", 2, "Scanner: nothing mouldy or leaking."],
			["uv", 3, "UV: the manifest seal must glow (8 points)."],
			["labels", 3, "All Labels: medicine needs a hologram and correct spelling."],
			["labels", 4, "All Labels: no recalled batch."],
		],
		"decide": [["accept", "All checks pass. The goods go into your stores."], ["reject", "Even ONE item or paper has a problem."]],
		"buttons": [
			["Manifest", 1, "The delivery paper: what SHOULD be on the table."],
			["Count", 1, "Counts what is REALLY on the table."],
			["All Labels", 1, "Lists every item's label. Tap one to look closely."],
			["Next Item", 1, "Looks at the items one by one."],
			["Driver / Supplier", 1, "Optional hints. A poor supplier deserves a closer look."],
			["Stores", 1, "Your stock and what is coming next."],
			["Scanner", 2, "Finds spoiled items."],
			["Lab Test", 3, "Proves whether the selected item is fake. Limited uses."],
			["UV", 3, "Tests the manifest seal."],
		],
		"tips": ["Food, medicine and parts in your stores go down with every delivery. If one runs out you lose, so do not reject good goods."],
		"hints": {"missing": "Use Count and compare with the manifest Quantity.", "Expired": "Open All Labels and compare each date with today.", "spoiled": "Use the Scanner.", "forged seal": "Use UV on the manifest.", "Counterfeit": "In All Labels, look for a missing hologram or odd spelling.", "recalled": "Compare each batch with today's recalled batch."},
	},
	"zombie": {
		"goal": "Screen survivors. Keep the infected out without abandoning healthy people.",
		"steps": [
			["arms", 1, "Arms: a bite is two curved rows of punctures (check the neck too)."],
			["temp", 1, "Temperature: normal is 36.1 to 37.4 °C."],
			["eyes", 1, "Eyes: bloodshot or dark veins means infection."],
			["ask", 1, "Question: does their story explain what you see?"],
			["bag", 2, "Bag: any blood-soaked belongings?"],
			["records", 3, "Records: is the certificate real?"],
		],
		"decide": [["deny", "They are bitten, or the certificate is fake."], ["quarantine", "Unsure: fever with no clear cause, veins or red eyes, early signs, or contaminated things."], ["allow", "Healthy, or the symptoms have a clear harmless cause."]],
		"buttons": [
			["Eyes", 1, "Close look at the face."],
			["Temperature", 1, "Takes their temperature."],
			["Arms", 1, "Asks them to roll up their sleeves."],
			["Question", 1, "Ask where they came from and how they feel."],
			["Records", 1, "Immunity certificate, if any."],
			["Bag", 1, "Looks through their belongings."],
			["Blood Test", 1, "Positive always means infected. Very few kits."],
		],
		"tips": ["Sun, a cold, old scars and dog scratches (straight parallel lines) are harmless.", "A real certificate starts with IM-7 and is signed exactly Dr. Ilse Varga."],
		"hints": {"bitten": "Use Arms and look at the neck.", "hiding": "Check Eyes and Temperature.", "first hours": "Take the Temperature, listen to the story, or use a Blood Test.", "contaminated": "Search the Bag.", "forged": "Read the certificate letter by letter, then check Arms.", "healthy": "A normal temperature and a harmless explanation mean ALLOW.", "not infected": "Sun, colds, scars and dog scratches are harmless."},
	},
	"quarantine": {
		"goal": "Send the sick to isolation, the exposed to quarantine, and everyone else home.",
		"steps": [
			["records", 1, "Records: were they in an outbreak region, and how many days ago?"],
			["temp", 1, "Temperature: compare with today's disease signs."],
			["ask", 1, "Symptoms: what do they feel?"],
			["skin", 2, "Skin: any red spotted rash?"],
			["lungs", 3, "Listen: any wet crackles?"],
		],
		"decide": [["isolate", "Has a disease's signs AND was in its region within its incubation days."], ["quarantine", "No signs, but was in that region within the incubation days."], ["clear", "Never there, or there too long ago."]],
		"buttons": [
			["Records", 1, "Travel history."],
			["Temperature", 1, "Takes their temperature."],
			["Symptoms", 1, "Ask how they feel."],
			["Skin", 1, "Checks arms for a rash."],
			["Listen", 1, "Stethoscope on the lungs."],
			["Face", 1, "Close look at the face."],
			["Rapid Test", 1, "Positive means infected. It can miss a very new infection."],
		],
		"tips": ["Colds, heat and allergies are not outbreaks.", "Nervous hands without travel to an outbreak region mean nothing."],
		"hints": {"Infected": "Match temperature, symptoms, skin and lungs to the disease, then check the travel date.", "Exposed": "Count the days since they left the region.", "No outbreak": "Without recent travel to an outbreak region, they can go."},
	},
	"prison": {
		"goal": "Admit lawful visitors, turn away rule breakers, and raise the alarm for danger.",
		"steps": [
			["docs", 1, "Papers: ID unexpired? Pass dated TODAY?"],
			["face", 1, "Face: is the ID photo this person?"],
			["register", 2, "Register: same number, name, block, and visitor approved?"],
			["search", 3, "Search: any phone, laptop, weapon or drugs?"],
			["uv", 4, "UV Lamp: the pass seal must glow."],
		],
		"decide": [["admit", "Everything checks out."], ["deny", "A rule is broken but it is not dangerous."], ["alert", "Weapon, explosive, drugs, forged pass, or (from day 3) someone else's photo."]],
		"buttons": [
			["Papers", 1, "ID, visitor pass and bar licence."],
			["Face", 1, "Zooms in on the visitor."],
			["Question", 1, "Ask about the visit."],
			["Register", 2, "The prison's record."],
			["Detector", 3, "Beeps at metal, including harmless keys."],
			["Search", 3, "X-rays their belongings."],
			["UV Lamp", 4, "Tests the pass seal."],
		],
		"tips": ["Lawyers (Legal) need a valid bar licence and do not have to be on the approved list.", "Keys are allowed."],
		"hints": {"expired": "Read every expiry date in Papers.", "photograph": "Use Face and compare with the ID.", "dated": "The pass must show today's date.", "not for today": "The pass must show today's date.", "register": "Compare the Register with the pass line by line.", "approved list": "Read Approved visitors in the Register.", "Electronic": "Use Search.", "carry in": "Use Search, then raise the ALARM.", "Drugs": "Use Search, then raise the ALARM.", "forged": "Use UV Lamp, then raise the ALARM.", "13:00": "Maximum security: visits only 13:00 to 15:00.", "locked down": "During lockdown only legal visitors enter that block."},
	},
	"night": {
		"goal": "Watch six cameras. Send the guard after intruders before they get away.",
		"steps": [
			["", 1, "A blinking camera button: tap it."],
			["", 1, "Masked or hooded and climbing, creeping or lingering: INTRUDER."],
			["", 1, "Lantern, tonight's armband, dog or loose cloth: ALL CLEAR."],
			["", 3, "Guard uniform with the WRONG armband: INTRUDER."],
			["", 3, "Some sensors are broken: also check quiet cameras."],
		],
		"decide": [["intruder", "Sends the patrol guard to the camera you are watching."], ["clear", "Marks what you see as harmless."]],
		"buttons": [
			["1 to 6", 1, "Switch camera."],
			["Wall", 1, "See all cameras at once. Tap a screen."],
			["Night Vision", 1, "See in the dark. Uses power."],
			["Floodlight", 1, "Lights the area. Uses a lot of power."],
			["Torch", 1, "Small spotlight."],
			["Breaker", 2, "Restores power after a failure."],
		],
		"tips": ["Drag to look around and pinch to zoom in on armbands.", "After INTRUDER the guard is busy for a few seconds."],
		"hints": {},
	},
}

static func info(id: String) -> Dictionary:
	return GAMES[id]

## Steps that already apply on this day.
static func steps(id: String, day: int) -> Array:
	return GAMES[id].steps.filter(func(s): return day >= s[1])

## Where to look next time, for each violation named in a result message.
static func hints_for(id: String, message: String) -> Array:
	var out: Array = []
	var table: Dictionary = GAMES[id].hints
	for key in table:
		if key in message and not table[key] in out:
			out.append(table[key])
	return out
