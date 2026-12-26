extends RefCounted

# Each experiment varies one factor. The other factor and target stay fixed.
const CHAPTERS = [
	[
		{
			"title": "The Silent Bell",
			"story": "Every morning, the mill bell woke Ali before school. Today he heard tapping on the window instead. Grandpa Hakim's bird carried a blue ribbon with a small key tied to the end.\nAli unlocked Grandpa's chest, but the heavy lid was stuck. He wedged a stick beneath it and remembered the balance game they used to play in the workshop.",
			"task": "The lid resists with 10 N·m of torque. Where should you push with 4 N of force to lift it using the shortest lever arm?",
			"factor": "Lever arm length (m)", "fixed": 4, "goal": 10, "start": 1, "mode": "lift",
			"hint": "Move your hand farther from the pivot. Each extra meter adds 4 N·m of torque.",
			"end": "The lid lifted. Inside lay a map of the valley with a blue line ending at the mill. Grandpa had written below: 'If the bell falls silent, follow the stream.' Ali set off toward the giant log."
		},
		{
			"title": "Secret of the Tilted Bridge",
			"story": "Past the tunnel, Ali found the mail cart stuck on a small seesaw bridge. Letters were sliding one by one toward the crack between the planks.\nAli grabbed the cart's rope. The postman called out: 'If you lift that end too high, the letters will spill out the other side!'",
			"task": "The cart exerts 12 N·m of torque. Set the force at a distance of 2 meters so the bridge levels out.",
			"factor": "Force (N)", "fixed": 2, "goal": 12, "start": 3, "mode": "balance",
			"hint": "Both torques must match exactly. Divide the cart's torque by the lever arm length.",
			"end": "The cart crossed safely. The postman handed Ali a damp letter from Grandpa. All that remained legible was a sketch of three brass gear teeth and the words: 'Under the fig tree.'"
		},
		{
			"title": "Under the Fig Tree",
			"story": "Beneath the roots, Ali spotted the edge of a brass gear. When he tugged it, a heavy stone shifted above it and he heard a faint chirp—a bird's nest was on the other side!\nAli wedged a stick between the stone and the root. He had to lift the stone just enough before it could roll toward the nest.",
			"task": "Using 3 N of force, pick the shortest lever arm whose torque exceeds 12 N·m.",
			"factor": "Lever arm length (m)", "fixed": 3, "goal": 12, "start": 2, "mode": "lift",
			"hint": "At equality the stone balances. You need one step past the balance point.",
			"end": "Ali picked up the gear and lowered the stone gently. Between its teeth was red sand from Sunset Pass. Beyond the hills, a rolling boulder rumbled—and then stopped dead."
		}
	],
	[
		{
			"title": "Knocks Behind the Rocks",
			"story": "Ali reached the pass at sunset. He tapped the mine rail three times, and someone far away tapped back the same rhythm—Grandpa was on the other side!\nA small cart with a signal bell sat on the rails. If it arrived with the right impact, Grandpa would know Ali heard him.",
			"task": "The cart has a mass of 3 kg. Set its speed so its momentum reaches 12 kg·m/s at the bell.",
			"factor": "Speed (m/s)", "fixed": 3, "goal": 12, "start": 1, "mode": "speed",
			"hint": "Multiply mass by speed. Each extra 1 m/s adds 3 units of momentum.",
			"end": "The bell rang out. Grandpa shouted: 'I'm okay, Ali! A rockslide blocked the channel. Clear the pass first, and watch the wooden stopper on the slope!'"
		},
		{
			"title": "The Quarry Cart",
			"story": "The timber barrier splintered, revealing a line of quarry carts through the dust. Grandpa waved his lantern from the opposite ledge.\nOn the first cart sat Grandpa's toolbox. Ali couldn't change the speed of the tow rope, but he could change the cart's load.",
			"task": "Speed is fixed at 4 m/s. Choose the total mass that gives the cart a momentum of 20 kg·m/s.",
			"factor": "Total mass (kg)", "fixed": 4, "goal": 20, "start": 2, "mode": "mass",
			"hint": "The cart's own mass counts too. Doubling mass doubles momentum at the same speed.",
			"end": "The toolbox reached Grandpa. He pulled out a long wrench and unlocked the sluice gate. Both waited for rushing water, but heard only the whistling wind."
		},
		{
			"title": "The Final Load",
			"story": "Grandpa shone his lantern down the channel. A plug of mud blocked the drain right in front of a fragile clay pipe. One cart remained on the track.\n'I know how to build momentum,' Ali said, 'but this time we need to dial it back.' He placed his hand on the cart's brake.",
			"task": "The cart's mass is 6 kg. Reduce its speed until its momentum is exactly 18 kg·m/s.",
			"factor": "Speed (m/s)", "fixed": 6, "goal": 18, "start": 7, "mode": "speed",
			"hint": "This load is heavier than the bell cart. Lower the speed until both marks match.",
			"end": "The mud cleared and fresh water poured through. Ali ran beside the stream until he spotted the blue ribbon tied to a post by the river under an old sign: 'Mill Crossing.'"
		}
	],
	[
		{
			"title": "A Boat from a Crate",
			"story": "The river was wide, and the crossing Grandpa drew on the map lay underwater. Ali placed the gear inside a wooden crate; it dipped slightly and steadied.\nGrandpa had etched measurement lines on the side for displaced water. Ali remembered testing paper boats in the workshop basin.",
			"task": "The crate and gear weigh 40 N. Each liter of displaced water gives about 10 N of buoyancy. How many liters are needed to balance?",
			"factor": "Displaced water volume (L)", "fixed": 10, "goal": 40, "start": 2, "mode": "volume",
			"hint": "When floating steadily, buoyant force equals weight. Count how many tens make 40.",
			"end": "The gear stayed dry. Ali spotted a switch on the riverbed and a rope stretched between the banks. How could he trip the switch and cross without getting the gear wet?"
		},
		{
			"title": "Weight in the Deep",
			"story": "Past the log bridge, Ali found the mill lock shut. Above it hung a counterweight, and a float would trip the latch if the water rose to the mark. Only two blocks could fit in the basin.\nBeyond the lock sat a ferry pulled by a sunken basket. Ali opened Grandpa's notebook to read about the weight-bag experiment.",
			"task": "When fully submerged, water pushes the bag upward with 30 N of buoyancy. Choose the smallest weight that makes it sink.",
			"factor": "Weight (in tens of N)", "fixed": 10, "goal": 30, "start": 1, "mode": "sink",
			"hint": "At 30 N both forces balance. Weight must exceed buoyancy for the bag to sink to the bottom.",
			"end": "The bag sank. Grandpa had noted underneath: 'For the pulley to turn, the weight remaining after buoyancy must overcome friction.' Beyond the ferry lay a low arch. How much load could the raft carry to pass beneath it while keeping its deck dry?"
		},
		{
			"title": "The Bell Returns",
			"story": "Ali fitted the gear into the heart of the mill. The wheel turned halfway and stopped. Grandpa pointed to a small float controlling the water intake—its cap was punctured.\nAli gathered cork blocks and tied them together. Each block added 1 liter to the volume the float could displace before submerging.",
			"task": "The assembly weighs about 50 N. Pick the smallest total volume that lets it float with part of it above water.",
			"factor": "Total volume (L)", "fixed": 10, "goal": 50, "start": 3, "mode": "float",
			"hint": "Maximum buoyant force must exceed the weight. Five liters only match the weight when fully submerged.",
			"end": "The float rose and the sluice opened. The wheel spun and the bell rang three times. The village children answered with three knocks on the garden wall.\nThe next morning, Ali woke before the bell. On the workshop door, Grandpa had hung a new hand-painted sign: 'Hakim & Ali's Workshop.'"
		}
	]
]
