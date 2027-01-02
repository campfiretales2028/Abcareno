class_name LocaleManager
extends RefCounted

const SETTINGS_PATH := "user://settings.cfg"
const SECTION := "settings"
const KEY_LANGUAGE := "language"
const LANG_AR := "ar"
const LANG_EN := "en"
const EN_VOICE_DIR := "res://assets/sfx/voice/en/"
const EN_TIMINGS_PATH := "res://assets/sfx/voice/en/voice_timings_en.json"

static var _loaded: bool = false
static var _lang: String = LANG_EN
static var _en_timings_loaded: bool = false
static var _en_timings: Dictionary = {}

const AR_TO_EN := {
	# Level titles & hints (level_1, level_2, level_3)
	"المرحلة 1 / 6 • رحلة الوادي الأخضر": "Level 1 / 6 • Green Valley Journey",
	"ادفع الصندوق على جذع الشجرة المرتكز فوق الصخرة لترفع الطرف الآخر وتبدأ رحلتك في الوادي!": "Push the crate onto the log resting on the boulder to lift the other end and begin your journey!",
	"المرحلة 2 / 6 • الطاقة والزخم (الزخم = الكتلة × السرعة)": "Level 2 / 6 • Energy & Momentum (Momentum = Mass x Velocity)",
	"اقفز فوق الصخرة وادفع الصندوق حتى يقترب من الحاجز. ارجع وادفع الصخرة لتكتسب زخمًا كافيًا لكسره!": "Jump onto the boulder and push the crate closer to the barrier. Go back and push the boulder to build enough momentum to smash it!",
	"المرحلة 3 / 6 • الطفو والغوص (قوة الطفو = الكثافة × الحجم × الجاذبية)": "Level 3 / 6 • Buoyancy & Sinking (Buoyant Force = Density x Volume x Gravity)",
	"ادفع الطوف والثقل إلى الماء. اقفز على الطوف واسحب لأسفل باستمرار لتشدّ الحبل حتى الضفة الأخرى.": "Push the raft and weight into the water. Hop onto the raft and pull down continuously to draw the rope to the far bank.",
	"المرحلة 1 • قانون الرافعة (العزم = القوة × المسافة)": "Level 1 • Law of Levers (Torque = Force x Distance)",
	"ادفع الصندوق على الطرف الأيسر للرافعة لترفع الطرف الأيمن وتقفز نحو المخرج.": "Push the crate onto the left end of the lever to lift the right end and jump to the exit.",

	# Flashback Mentor titles & formulas
	"ذكرى الجد حكيم": "Grandpa Hakim's Memory",
	"قانون الرافعة والعزم": "Law of Levers & Torque",
	"العزم = القوة × المسافة": "Torque = Force × Distance",
	"الارتفاع وطاقة الوضع": "Height & Potential Energy",
	"طاقة الوضع = الكتلة × الجاذبية × الارتفاع": "Potential Energy = Mass × Gravity × Height",
	"الطاقة والزخم": "Energy & Momentum",
	"طاقة الوضع ← طاقة الحركة والزخم": "Potential Energy → Kinetic Energy & Momentum",
	"حفظ الطاقة والزخم": "Conservation of Energy & Momentum",
	"الزخم = الكتلة × السرعة": "Momentum = Mass × Velocity",
	"قاعدة أرخميدس والطفو": "Archimedes' Principle & Buoyancy",
	"قوة الطفو = الكثافة × الحجم × الجاذبية": "Buoyant Force = Density × Volume × Gravity",

	# Quarry area (level_2)
	"عربة المنجم • حمّل الصندوقين، أزح المصدّ الخشبي ثم ادفع العربة.": "Mine Cart • Load both crates, push aside the wooden chock, then push the cart.",
	"الشجرة المائلة • مهّد الطريق للصخرة الصغيرة كي تُسقط الشجرة.": "Leaning Tree • Clear the path for the small boulder to topple the tree.",
	"الجسر الهش • أبطئ العربة قبل الجسر من دون أن تفقد زخمها كله.": "Fragile Bridge • Slow the cart before the bridge without losing all its momentum.",
	"بوابة المحجر • انقل زخم الصخرة إلى العربة المحمّلة.": "Quarry Gate • Transfer the boulder's momentum into the loaded cart.",
	"اقفز أمام العربة وادفع المصدّ إلى اليمين، ثم ارجع خلف العربة.": "Jump in front of the cart and push the chock right, then return behind the cart.",
	"سدّ الحفرة بالصندوق، ثم ارجع وادفع الصخرة الكبيرة نحو الصغيرة.": "Plug the gap with the crate, then go back and push the large boulder into the small one.",
	"اقفز فوق العربة وادفع صندوقًا واحدًا من المنصة إلى السكة، ثم ارجع للعربة.": "Jump over the cart and push one crate from the deck onto the track, then return to the cart.",
	"حمّل العربة واسدد الحفرة. قرّب العربة من الصخرة ثم ادفع الصخرة من أعلى.": "Load the cart and plug the gap. Bring the cart near the boulder, then push the boulder from above.",
	"٢   •   عربة المنجم": "2   •   Mine Cart",
	"٣   •   الشجرة المائلة": "3   •   Leaning Tree",
	"٤   •   الجسر الهش": "4   •   Fragile Bridge",
	"٥   •   بوابة المحجر": "5   •   Quarry Gate",
	"العربة أبطأ من اللازم": "Cart too slow",
	"انهار الجسر": "Bridge collapsed",
	"انفتح الطريق": "Path cleared!",
	"الزخم غير كافٍ": "Not enough momentum",
	"توقّفت الحركة": "Movement stopped",
	"اضغط «إعادة ↻» للمحاولة": "Press \"Retry\" to try again",
	"اضغط «إعادة ↻» للمحاولة من جديد": "Press \"Retry\" to try again",

	# River reach (level_3)
	"جسر الجذوع": "Log Bridge",
	"هويس الطاحونة": "Mill Lock",
	"عبّارة الحبال": "Rope Ferry",
	"القنطرة المنخفضة": "Low Arch",
	"ادفع الطوفين، ثم انحنِ فوق كل طوف لتشدّ حبل الضفة.": "Push both rafts, then crouch on each raft to pull the bank rope.",
	"انحنِ عند مقبض لاختيار كتلة. لديك مكان لكتلتين لرفع الماء ٢٤ سم.": "Crouch at a handle to choose a block. Room for two blocks to raise water 24 cm.",
	"اختر ثقلًا بسحب المقبض، ثم ادفعه من مقدمة العبّارة ليشدّ الحبل.": "Choose a weight by pulling the handle, then push it off the ferry bow to tension the cable.",
	"اختر حمولةً وادفعها على الطوف. انحنِ لتشدّ الحبل تحت القنطرة.": "Choose a load and push it onto the raft. Crouch to pull the rope under the arch.",
	"القفز يحتاج مسافة للركض. اسحب الحبل حتى يشدّ حبل الربط الخلفي.": "Jumping needs a running start. Pull the rope until the rear tether draws tight.",
	"الجسم الغارق يزيح حجمه. قارن أحجام الكتل، لا أوزانها وحدها.": "A submerged body displaces its own volume. Compare sizes, not weight alone.",
	"كل حمولة حجمها لتران. اطرح وزن لترين من الماء من وزن الحمولة.": "Each load is 2 liters. Subtract the weight of 2 L of water from the load's weight.",
	"الحمولة الخفيفة لا تخفض السطح كفاية. والثقيلة تغمره بالماء.": "A light load will not lower the deck enough. A heavy one will sink it.",
	"الحمولة مكتملة • أعد المحاولة لتغييرها": "Load full • Retry to change it",
	"ادفع الكتلة الأولى إلى الحوض": "Push the first block into the basin",
	"أحسنت! تابع السير على الضفة.": "Well done! Continue along the bank.",
	"الحجم المزاح قليل • أعد المحاولة بكتلة أكبر": "Displaced volume too small • Retry with a larger block",
	"الخشب يطفو • أعد المحاولة": "Wood floats • Retry",
	"قوة الشدّ لا تتغلّب على الاحتكاك • أعد المحاولة": "Pull force cannot overcome friction • Retry",
	"السطح مرتفع عن الممر • بدّل الحمولة": "Deck too high for the arch • Swap the load",
	"لا يبقى ارتفاع آمن فوق الماء • خفّف الحمولة": "Not enough freeboard above water • Lighten the load",
	"استمر بالانحناء لشدّ الحبل": "Keep crouching to pull the rope",
	"انحنِ": "Crouch",
	"انحنِ على الطوف لشدّ الحبل": "Crouch on the raft to pull the rope",
	"كل ثقل حجمه لتران": "Each weight is 2 liters",
	"ادفع الثقل إلى الماء": "Push the weight into the water",
	"الحمولة تخفض الطوف": "Load lowers the raft",

	# Movement tip (level_1)
	"جرّب المشي الآن\nاسحب يمينًا وثبّت إصبعك لتواصل المشي.\nاسحب يسارًا للرجوع، وارفع إصبعك لتتوقف.": "Try walking now\nSwipe right and hold to keep walking.\nSwipe left to go back, lift to stop.",
	"أحسنت! جرّب القفز الآن\nاسحب لأعلى وثبّت إصبعك لتقفز عاليًا.\nأفلت مبكرًا لقفزة قصيرة، واسحب لأسفل لتنحني.": "Great! Now try jumping\nSwipe up and hold to jump high.\nRelease early for a short hop, swipe down to crouch.",
	"اقفز إلى اليمين\nاسحب لأعلى نحو اليمين بشكل مائل.\nثبّت إصبعك لتقفز لمسافة أطول.": "Jump to the right\nSwipe diagonally up-right.\nHold your finger to jump farther.",
	"اقفز إلى اليسار\nاسحب لأعلى نحو اليسار بشكل مائل.\nثبّت إصبعك لتقفز أبعد، وأفلت مبكرًا لتقفز أقرب.": "Jump to the left\nSwipe diagonally up-left.\nHold to jump farther, release early for a shorter jump.",
	"إعادة المحاولة": "Retry",
	"المرحلة 4 / 6 • الطريق المقطوع (الموصلات والعوازل)": "Level 4 / 6 • The broken circuit",
	"خذ خامة من الرف وضعها في الفراغ لتوصيل الكهرباء.": "Take a material from the shelf and fill the gap.",
	"ذكرى الجد حكيم • الموصلات والعوازل": "Grandpa Hakim • Conductors and insulators",
	"مش كل المواد بتسمح للتيار الكهربائي إنه يعدي خلالها يا علي.": "Ali, only certain materials let electric current pass through them.",
	"المرحلة 6 / 6 • قوة المغناطيس": "Level 6 / 6 • Magnetic power",
	"المس سليم ثم المفتاح الأرضي لتشغيل الونش المغناطيسي.": "Tap Salim, then the floor switch to power the magnetic crane.",
	"ذكرى الجد حكيم • المغناطيس الكهربائي": "Grandpa Hakim • The electromagnet",
	"افتكر يا علي، المغناطيس ده بيفقد قوته لما التيار الكهربائي يفصل.": "Remember, Ali, this magnet loses its pull when the current stops.",
	"الفصل 1 • 🌿 رحلة الوادي الأخضر": "Chapter 1 • Green Valley",
	"ادفع الصندوق لتصعد الحافة ثم تسلّق الأعشاب المعلّقة نحو الهضبة!": "Push the crate to reach the ledge, then climb the hanging vines.",
	"برافو عليك يا بطل... وصلت للحافة العالية، بس نطّة واحدة مش هتكفي تطلّعك فوق.": "Great job! You reached the ledge, but one jump won't get you to the top.",
	"في الفيزياء، عشان تتغلب على الجاذبية وتوصل لارتفاع أكبر، لازم تبذل شغل وتخزّن طاقة وضع خطوة بخطوة.": "To climb against gravity, you do work and gain potential energy with every step.",
	"لو قسمت المسافة العالية لدرجات صغيرة، جسمك يقدر يرفع نفسه بسهولة من غير ما يتعب.": "Break the climb into smaller steps to make it easier.",
	"زُق الصندوق الخشبي جنب الحافة واستخدمه كدرجة، وبعدها امسك في الأعشاب المعلّقة واتسلّق لفوق لحد الهضبة.": "Push the crate next to the ledge. Step up and climb the vines to the plateau.",
	"حرر الصخرة الكبيرة بإبعاد السدادة الخشبية لتحطم السد القديم أسفل التل!": "Move the wooden stop and release the boulder to break the old dam.",
	"استنّى يا علي وبُص كويس على الصخرة الكبيرة اللي واقفة فوق قمة التل.": "Wait, Ali. Look at that big boulder on the hill.",
	"طول ما الصخرة عالية كده، هي مخزّنة جواها طاقة وضع كبيرة جداً بسبب ارتفاعها ووزنها التقيل.": "Its height and mass give it a lot of gravitational potential energy.",
	"أول ما تسيبها تتدحرج على المنحدر، الجاذبية بتحوّل طاقة الوضع دي لسرعة عالية وزخم قوي جداً.": "As it rolls downhill, potential energy becomes kinetic energy and its momentum grows.",
	"ابعد السدادة الخشبية الصغيرة من قدامها، وسيب الصخرة تنزل بكل زخمها وتكسّر السد الخشبي القديم وتفتحلك الطريق.": "Move the wooden stop so the boulder can smash through the old dam.",
	"أهلاً يا علي... فاكر لما كنا في الورشة بنجرّب نرفع الحجر التقيل بعصاية خشب صغيرة؟": "Hi Ali! Remember lifting a heavy stone with a stick in the workshop?",
	"وقتها علّمتك قانون الرافعة والعزم... العزم بيساوي القوة مضروبة في المسافة بينها وبين نقطة الارتكاز.": "We used a lever. Torque equals force times the perpendicular distance from the pivot.",
	"يعني كل ما تحط الوزن على الطرف البعيد عن الصخرة، قوتك بتتضاعف من غير ما تحتاج مجهود كبير.": "Apply your force farther from the pivot to produce more torque.",
	"دلوقتي زُق الصندوق الخشبي على الطرف الشمال لجذع الشجرة، عشان يضغط لتحت ويرفعلك الطرف التاني وتعبر الوادي.": "Push the crate onto the left end of the log. Its weight lifts the other end so you can cross.",
	"المرحلة 2 / 3 • ⚡ الطاقة والزخم (الزخم = الكتلة × السرعة)": "Level 2 • Energy and momentum",
	"المرحلة دي بتفكرني بتجربة الكورة التقيلة اللي عملناها سوا... هنا هنستخدم قانون حفظ الطاقة والزخم.": "Remember our experiment with the heavy ball? Let's use energy and momentum again.",
	"الزخم بيساوي الكتلة مضروبة في السرعة، يعني كل ما الجسم يكون تقيل وسريع، قوة تصادمه بتبقى هايلة.": "Momentum is mass times velocity. Heavy objects moving fast have lots of momentum.",
	"لو حاولت تكسر الحاجز بنفسك مش هتقدر، لأن وزنك صغير... لكن الصخرة التقيلة فوق المنحدر عندها طاقة جاهزة.": "You can't break the barrier on your own. Look at the boulder up the slope.",
	"نُط بحذر فوق الصخرة، وزُق السدادة الخشبية لقدّام، عشان تنطلق الصخرة وتكتسب سرعة وزخم يحطّموا الحاجز بالكامل.": "Jump over it carefully and move the wooden stop. Give the boulder room to build up speed.",
	"المرحلة 3 / 3 • 💧 الطفو والغوص (قوة الطفو = الكثافة × الحجم × الجاذبية)": "Level 3 • Buoyancy and diving",
	"خلي بالك قدامك حوض ميه عميق وبوابة مقفولة... وهنا وقت قاعدة أرخميدس للطفو والكثافة!": "A deep pool and a locked gate! Let's try Archimedes' principle.",
	"الميه دايماً بتدفع أي جسم ينزل فيها لفوق بقوة طفو... لكن مصير الجسم بيتحدد حسب كثافته مقارنة بالميه.": "Water pushes up on objects. Compare their average density with the density of water.",
	"الحديد كثافته أكبر بكتير من الميه، فبيغوص لتحت مهما كان... أما الخشب فكثافته أقل، عشان كده بيطفو على السطح.": "This solid iron weight is denser than water and sinks. This wood is less dense and floats.",
	"وقّع الثقل الحديدي في الميه عشان يغوص ويضغط المفتاح ويفتح البوابة، وبعدها زُق الطوف الخشبي ونُط فوقه للناحية التانية.": "Drop the iron weight onto the underwater switch. Then push the raft in and hop aboard.",
	"المرحلة 5 / 6 • إيد واحدة متسقفش": "Level 5 / 6 • Better together",
	"جرّب تقف على زر وشوف إيه اللي بيتغيّر.": "Stand on a switch and see what changes.",
	"ذكرى الجد حكيم • المفاتيح على التوالي": "Grandpa Hakim • Switches in series",
	"يا علي، المفتاحين دول على التوالي. لازم الاتنين يتقفلوا في نفس الوقت علشان التيار يعدّي.": "Ali, these switches are in series. Both must close together for current to flow.",
	"تحديث إجباري": "Update required",
	"يتوفر تحديث جديد": "New update available",
	"يتوفر تحديث جديد للعبة، يرجى التحديث للمتابعة.": "Update the game to continue.",
	"تحديث الآن": "Update now",
	"لاحقًا": "Later",
	"عبقرينو": "Abqareno",
	"متابعة اللعب": "Continue",
	"ابدأ من البداية": "Start over",
	"خشب": "Wood",
	"مطاط": "Rubber",
	"حديد": "Iron",
	"نحاس": "Copper",
	"سليم": "Salim",
	"إيه ده! ما أنا وصلت الطرفين أهو!": "What? I connected both ends!",
	"علي": "Ali",
	"استنى يا سليم… أنا فاكر جدو حكيم كان بيقول لي حاجة عن الكهرباء.": "Wait, Salim. Grandpa Hakim told me something about electricity.",
	"الجد حكيم": "Grandpa Hakim",
	"المطاط عازل برضه يا علي… التيار مش هيعدي. جرّب مادة تانية!": "Rubber is an insulator too, Ali. Try a different material.",
	"برافو! المعدن وصّل الكهرباء… بس استنى! الشبكة اللي في الأرض بدأت تطلّع شرارة!": "Great, the metal conducts! But look at the sparks on the floor!",
	"الأرض بقت بتكهرب! لازم نفرش عليها مادة عازلة (مطاط أو خشب) عشان نعدّي بأمان.": "The grate is live! Cover it with rubber or wood in this puzzle.",
	"آخ! الأرض بتكهرب! محتاجين نفرش فوقها مادة عازلة تمنع الكهرباء عن رجلينا.": "Ouch! We need an insulator between our feet and the grate.",
	"الله! العازل غطّى الكهرباء وبقيت تقدر تمشي فوقها بأمان!": "It worked! We can cross the covered grate now.",
	"شاطر يا علي! العازل مش بس بيوقف التيار، ده كمان بيحمينا من الكهرباء.": "Good work, Ali! Insulators help protect us from electric current.",
	"فاضل آخر فراغ جنب الباب… هجيب المعدن التاني علشان أوصّل التيار للمحرك!": "One gap left. I'll get the other metal for the motor.",
	"يا سلام عليك يا عبقري! طب ما كنت تقول من الأول!": "Nice one, genius! You could have told me sooner!",
	"١/٣ • خذ خامة من الرف وضعها في الفراغ الأول لتوصيل الكهرباء.": "1/3 • Pick a material from the shelf and fill the first gap.",
	"ضع القطعة  E": "Place piece  E",
	"القطعة دي راكبة بالفعل… اختار خامة تانية من الرف.": "That piece is in use. Choose another.",
	"شايل: %s — امشِ للفراغ الأول (الطاولة) واضغط «ضع القطعة».": "Holding %s. Go to the workbench and tap Place piece.",
	"شايل: %s — امشِ للشبكة المكهربة في النص وافرشها فوقها.": "Holding %s. Cover the grate in the middle.",
	"شايل: %s — عدّي فوق العازل وامشِ للفراغ اللي جنب الباب.": "Holding %s. Cross the covered grate and go to the door.",
	"الفراغ الأول متوصّل بالفعل! كمّل ناحية الشبكة.": "The first gap is connected. Head to the grate.",
	"٣/٣ • ممتاز! الكهرباء عدّت بأمان تحت العازل. هات المعدن التاني وعدّي بيه للباب.": "3/3 • The grate is covered. Carry the other metal to the door.",
	"٢/٣ • الكهرباء وصلت للشبكة وبقت بتكهرب! هات عازل (مطاط أو خشب) وافرشه فوقها.": "2/3 • The grate is live! Cover it with rubber or wood.",
	"المادة دي عازلة مش بتوصّل التيار! ارجع للرف وجرّب معدن (حديد أو نحاس).": "That's an insulator. Try iron or copper.",
	"الشبكة معزولة بأمان! عدّي فوقها للفراغ اللي جنب الباب.": "The grate is covered. Cross to the gap by the door.",
	"جميل! فرشت العازل على الشبكة. دلوقتي وصّل الفراغ الأول بمعدن (حديد أو نحاس).": "Good! Now use iron or copper in the first gap.",
	"٣/٣ • ممتاز! العازل حماك من الكهرباء. هات المعدن التاني وعدّي بيه للباب.": "3/3 • Take the other metal across the covered grate.",
	"لأ! المعدن بيوصّل الكهرباء فهيكهربك برضه! هات عازل (مطاط أو خشب) من الرف.": "Metal conducts! Pick rubber or wood from the shelf.",
	"وصّل الفراغ الأول قبل ما توصّل المحرك!": "Connect the first gap before the motor.",
	"المادة دي عازلة مش هتوصّل للمحرك! هات المعدن التاني (حديد أو نحاس).": "That won't power the motor. Bring the other metal.",
	"المعدن التاني أكمل الدائرة! المحرك بيرفع الباب.": "Circuit complete! The motor is raising the door.",
	"الباب مفتوح. امشِ ناحية المخرج يا علي!": "The door is open. Walk to the exit, Ali!",
	"آخ! الشبكة بتكهرب! ارجع للرف وهات عازل (مطاط أو خشب) وافرشه فوقها.": "Ouch! Go back to the shelf and cover the grate with rubber or wood.",
	"افرش العازل": "Cover grate",
	"افرش هنا  E": "Cover here  E",
	"ضع القطعة": "Place piece",
	"في يدك": "Holding",
	"✓ راكبة": "In place",
	"استكشف أدوات الورشة المغناطيسية مع سليم.": "Explore the magnetic workshop with Salim.",
	"الونش محتاج كهرباء من المفتاح الأرضي.": "The floor switch powers the crane.",
	"شغّل المفتاح الأرضي الأول لتوصيل الكهرباء للونش.": "Power the floor switch first.",
	"الخشب مش بيتحرك! المغناطيس بيجذب الحديد بس.": "The wood stays put. The magnet attracts the iron box.",
	"1x: الصندوق التقيل بيتهز بس! جرّب تزوّد شدة التيار.": "1x only shakes the heavy box. Try more current.",
	"شدة المغناطيس والأقطاب": "Magnetic strength and poles",
	"كل ما تزوّد التيار الكهربائي، قوة المغناطيس بتزيد… ولما تعكس الأقطاب، التجاذب بيتحول لتنافر يا علي!": "More current makes this magnet stronger, Ali! Reverse its poles to change attraction to repulsion.",
	"القطبين أحمر (N) زي بعض فبيتنافروا! إيه القطب اللي بيجذب الأحمر؟": "Two red north poles repel. Which pole attracts red?",
	"الأزرق (S) بيجذب الأحمر (N) فالعربية ثابتة مكانها! ازاي تزُقّها؟": "Blue south attracts red north and holds the cart. How can you push it away?",
	"القفل لونه أزرق (S)… لما تشغّل أزرق (S) بيتنافر ويقفل أكتر!": "The lock is blue. Another south pole pushes it shut!",
	"سليم على الجزيرة… بص على القفل المغناطيسي الأزرق (S) جنب الباب!": "Salim is on the island. Look at the blue lock by the door.",
	"الصندوق الحديدي ضغط القفل البرتقالي وفتح الجسر الأول!": "The iron box hit the orange switch and opened the first bridge!",
	"فهمتها! القطبين المختلفين (N و S) بيتجاذبوا — الجسر التاني بيتمدّد!": "Opposite poles attract! The second bridge is extending.",
	"سليم وصل! ادخل الباب يا علي!": "Salim made it! Go through the door, Ali.",
	"تلميح: أي صندوق بيتأثر بالمغناطيس؟ وفين القفل اللي بيفتح الجسر الأول؟": "Which box is magnetic? Where is the first bridge switch?",
	"تلميح: الصندوق التقيل محتاج مغناطيس أقوى… بص على صندوق 0 / 1x / 2x.": "The heavy box needs more pull. Try the 0 / 1x / 2x control.",
	"تلميح: بص على لون القطب اللي على العربية (أحمر N)… الأقطاب المختلفة بتتجاذب والمتشابهة بتتنافر!": "The cart has a red north pole. Opposites attract and like poles repel.",
	"تلميح: القفل اللي جنب الباب لونه أزرق (S)… أي قطب يجذبه ويفتحه؟": "The lock is blue. Which pole will pull it open?",
	"◀ ونش Q": "◀ Crane Q",
	"ونش F ▶": "Crane F ▶",
	"مغناطيس E": "Magnet E",
	"قطب N أحمر": "Red N",
	"قطب S أزرق": "Blue S",
	"شدة التيار: 0": "Current 0",
	"مغناطيس: شغال": "Magnet on",
	"مغناطيس: مطفي": "Magnet off",
	"شدة التيار: 0 (مقفول)": "Current 0 (off)",
	"شدة التيار: 1x (ضعيف)": "Current 1x (low)",
	"شدة التيار: 2x (قوي)": "Current 2x (high)",
	"جارٍ تحميل المرحلة…": "Loading level…",
	"تعذّر تحميل المرحلة. حاول مرة أخرى.": "Couldn't load the level. Try again.",
	"🌳 الشجرة": "Map",
	"💡 الجد": "Grandpa",
	"إعادة ↻": "Retry",
	"✨ أحسنت يا علي! أكملت المرحلة!": "Well done, Ali! Level complete!",
	"🎉 مبروك يا علي! أنهيت جميع المراحل!": "Congratulations, Ali! All levels complete!",
	"المرحلة التالية ←": "Next level",
	"العب من البداية ↻": "Play again",
	"أعد التجربة ↻": "Retry puzzle",
	"🌳 شجرة المعرفة": "Knowledge Tree",
	"لم تنجح المحاولة • أعد من جديد": "Try again",
	"الزخم %d": "Momentum %d",
	"الزخم ≥ %d": "Momentum ≥ %d",
	"%d سم   •   الهدف 24 سم": "%d cm   •   Target 24 cm",
	"الباب مقفول. اختار زر قبل الباب.": "The gate is closed. Pick a switch on this side.",
	"ممتاز! زُقّ الصندوق على الزر ١ عشان الباب الأول يفضل مفتوح، وبعدين امشِ للزر ٣.": "Push the crate onto switch 1 to hold the gate, then walk to 3.",
	"خلّي الصندوق أو علي يضغط الزر التاني عشان التيار يعدّي.": "Use the crate or Ali to press the other switch.",
	"المس الزر اللي عايز سليم يقف عليه.": "Tap the switch you want Salim to stand on.",
	"المس سليم وبعدين المس زر في الدايرة.": "Tap Salim, then a switch in the circuit.",
	"الباب الأول اتفتح! لو الكهرباء فصلت هينزل ببطء… سيب الصندوق على الزر ١ وامشِ للزر ٣.": "Gate open! It lowers slowly without power. Leave the crate on 1 and walk to 3.",
	"الكهرباء فصلت فالباب الأول بينزل ببطء! زُقّ الصندوق على الزر ١ وخلّي سليم على الزر ٢.": "Power lost! Put the crate on 1 and Salim on 2.",
	"علي • البابين مفتوحين! اجري ورايا يا سليم قبل ما الباب الأخير يقفل!": "Ali • Both gates are open! Run after me before the last one closes!",
	"الباب الأخير قفل قبل ما نلحق! نرجع نفتحهم تاني ونجري سوا قبل ما يقفل.": "Too late! Open the gates and run together.",
	"زُقّ الصندوق الخشب على الزر ١، وخلّي سليم على الزر ٢، وامشِ للزر ٣ عشان البابين يفتحوا وسليم يجري!": "Put the crate on 1 and Salim on 2. Walk to 3 to open the gates.",
	"علي • شوفت يا سليم؟ لولاك ولولا الصندوق مكنتش هعرف أعدّي!": "Ali • We did it, Salim! Good thing we had that crate.",
	"سليم • كده بقينا خالصين! يلا نطلع من الباب يا علي!": "Salim • We're even! Let's go, Ali!",
	"سليم • طب ما أنا واقف بتفرج عليك ليه؟ قولّي أعمل إيه!": "Salim • Why am I standing here? Tell me how to help!",
	"المس سليم، وبعدين المس الزر اللي عايزه يقف عليه.": "Tap Salim, then a switch.",
	"الباب الأول اتفتح واتثبّت. راقب الأسلاك تحت رجليك.": "The first gate is locked open. Watch the wires below.",
	"سليم • إيه ده! الباب اترفع حتة ووقف… القفل الأخير متوصّل بالـ ٣ زراير مع بعض!": "Salim • The gate stopped halfway! All three switches control the last lock!",
	"علي • إنت أهم جزء في الدايرة يا سليم!": "Ali • You're the most important part of this circuit!",
	"الباب التاني له دايرة تانية. إيه الزرّين اللي متوصلين بيه؟": "The second gate has its own circuit. Which switches connect to it?",
	"علي • ٣ زراير وإحنا اتنين بس؟ زُقّ الصندوق الخشب على زر، وسليم على زر، وإنت على التالت!": "Ali • Three switches and two of us? Put the crate on one, Salim on another, then stand on the last one!",
	"سليم • كده بقينا خالصين يا عبقري! إيد لوحدها متسقفش!": "Salim • We're even, genius! It takes two to clap!",
	"الباب اتثبّت مفتوح. عدّي من البوابة يا علي!": "Gate locked open. Walk through, Ali!",
	"وادي الروافع": "Lever Valley",
	"ممرّ الغروب": "Sunset Pass",
	"معبر الطاحونة": "Mill Crossing",
	"الطريق المقطوع": "The broken circuit",
	"الموصلات والعوازل": "Conductors and insulators",
	"إيد واحدة متسقفش": "Better together",
	"مفتاحان على التوالي": "Switches in series",
	"قوة المغناطيس": "Magnetic power",
	"المغناطيس الكهربائي": "The electromagnet",
	"اكتملت %d من %d": "%d of %d complete",
	"شجرة المعرفة • تقدّم علي": "Knowledge Tree • Ali's progress",
	"الفيزياء": "Physics",
	"الكهرباء": "Electricity",
	"ابدأ": "Play",
	"مغلقة": "Locked",
	"أكمل «%s» لفتح المرحلة": "Finish %s to unlock",
	"العب مجددًا": "Play again",
	"متابعة": "Continue",
	"هل تريد مسح التقدّم والبدء من جديد؟": "Erase progress and start over?",
	"نعم، ابدأ": "Yes, start over",
	"إلغاء": "Cancel",
	"تعذّر تحميل المرحلة، حاول مرة أخرى.": "Level failed to load. Try again.",
	"المفتاح الأرضي  E": "Floor switch  E",
	"نادي سليم": "Call Salim",
	"المفتاح الأرضي": "Floor switch",
	"نادي سليم  E": "Call Salim  E",
	"ارفع الحجر بعصاية!": "Lift a rock with a lever!",
	"الكورة التقيلة بتكسب": "The heavier ball wins",
	"إيه اللي بيطفو وإيه بيغرق؟": "What floats and what sinks?",
	"المرحلة 1 / 6 • وادي الروافع": "Level 1 / 6 • Lever Valley",
	"زُق الصندوق على طرف الجذع الشمال، عشان الطرف التاني يرفعك وتعدّي الوادي!": "Push the crate onto the left end of the log to lift the other end and cross the valley!",
	"المرحلة 2 / 6 • ممرّ الغروب": "Level 2 / 6 • Sunset Pass",
	"قرّب الصندوق من الحاجز، وبعدين زُق الصخرة التقيلة عشان دفعتها تكسّره!": "Move the crate near the barrier, then push the heavy boulder to smash through it!",
	"١) نُط فوق الصخرة التقيلة الأول، وزُق الصندوق اللي قدّامها لحد تحت جنب الحاجز!": "1) Jump OVER the boulder first, then push the upper block all the way down to the barricade!",
	"المرحلة 3 / 6 • معبر الطاحونة": "Level 3 / 6 • Mill Crossing",
	"نزّل الطوف في المية، واقف عليه وشد الحبل لتحت عشان توصّل للضفة التانية.": "Push the raft into the water, stand on it and pull the rope down to reach the far bank.",
	"اسحب يمين عشان علي يمشي، وسيب صباعك عشان يقف.": "Swipe right to walk. Release to stop.",
	"برافو! اسحب لفوق عشان تنط، ولتحت عشان توطّي.": "Great! Swipe up to jump or down to duck.",
	"نط يمين: اسحب لفوق ويمين مع بعض.": "Swipe up and right to jump right.",
	"نط شمال: اسحب لفوق وشمال مع بعض.": "Swipe up and left to jump left.",
}


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		var saved := String(cfg.get_value(SECTION, KEY_LANGUAGE, LANG_EN))
		_lang = LANG_AR if saved == LANG_AR else LANG_EN
	else:
		_lang = LANG_AR


static func get_lang() -> String:
	_ensure_loaded()
	return _lang


static func is_en() -> bool:
	return get_lang() == LANG_EN


static func set_lang(lang: String) -> void:
	_ensure_loaded()
	_lang = LANG_AR if lang == LANG_AR else LANG_EN
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value(SECTION, KEY_LANGUAGE, _lang)
	cfg.save(SETTINGS_PATH)


static func tr_pair(ar_text: String, en_text: String) -> String:
	return en_text if is_en() else ar_text


static func text_dir() -> int:
	return Control.TEXT_DIRECTION_LTR if is_en() else Control.TEXT_DIRECTION_RTL


static func text_align_natural() -> HorizontalAlignment:
	return HORIZONTAL_ALIGNMENT_LEFT if is_en() else HORIZONTAL_ALIGNMENT_RIGHT


static func draw_dir() -> TextServer.Direction:
	return TextServer.DIRECTION_LTR if is_en() else TextServer.DIRECTION_RTL


static func tr_text(ar_text: String) -> String:
	if not is_en() or ar_text == "":
		return ar_text
	if AR_TO_EN.has(ar_text):
		return String(AR_TO_EN[ar_text])
	# Dynamic patterns
	if ar_text.begins_with("الزخم ≥ "):
		return "Momentum ≥ " + ar_text.substr("الزخم ≥ ".length())
	if ar_text.begins_with("الزخم "):
		return "Mom. " + ar_text.substr("الزخم ".length())
	if ar_text.contains("سم") and ar_text.contains("الهدف 24"):
		var num_part := ar_text.split(" ")[0]
		return "%s cm   •   Goal 24 cm" % num_part
	for k in ["انفتح الطريق", "الزخم غير كافٍ", "العربة أبطأ من اللازم", "انهار الجسر", "توقّفت الحركة"]:
		if ar_text.begins_with(k + "  •  "):
			return String(AR_TO_EN[k]) + ar_text.substr(k.length())
	return ar_text


static func _ensure_en_timings() -> void:
	if _en_timings_loaded:
		return
	_en_timings_loaded = true
	if not FileAccess.file_exists(EN_TIMINGS_PATH):
		return
	var txt := FileAccess.get_file_as_string(EN_TIMINGS_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		_en_timings = parsed


static func get_voice_key(stream: AudioStream) -> String:
	if stream == null:
		return ""
	return stream.resource_path.get_file().get_basename()


static func get_voice_stream(ar_stream: AudioStream, voice_key: String = "") -> AudioStream:
	if not is_en():
		return ar_stream
	var key := voice_key if voice_key != "" else get_voice_key(ar_stream)
	if key == "":
		return ar_stream
	var en_path := EN_VOICE_DIR + key + ".wav"
	if ResourceLoader.exists(en_path):
		var en_stream := ResourceLoader.load(en_path) as AudioStream
		if en_stream != null:
			return en_stream
	# Never play Arabic dialogue over English subtitles on the studio site.
	return null if OS.has_feature("studio_en") else ar_stream


static func dialogue_cue(key: String) -> AudioStream:
	var folder := EN_VOICE_DIR if is_en() else "res://assets/conductors/voice/"
	var path := folder + key + ".wav"
	if ResourceLoader.exists(path):
		return load(path) as AudioStream
	return null


static func voice_duration(stream: AudioStream) -> float:
	var localized := get_voice_stream(stream)
	return localized.get_length() if localized != null else stream.get_length()


static func get_en_captions(voice_key: String) -> PackedStringArray:
	var out := PackedStringArray()
	_ensure_en_timings()
	if not _en_timings.has(voice_key):
		return out
	var entry: Dictionary = _en_timings[voice_key]
	var arr: Variant = entry.get("captions", [])
	if typeof(arr) == TYPE_ARRAY:
		for item in arr:
			out.append(String(item))
	return out


static func get_en_caption_times(voice_key: String) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	_ensure_en_timings()
	if not _en_timings.has(voice_key):
		return out
	var entry: Dictionary = _en_timings[voice_key]
	var arr: Variant = entry.get("caption_times", [])
	if typeof(arr) == TYPE_ARRAY:
		for item in arr:
			out.append(float(item))
	return out


static var _english: Translation

static func prepare_translations() -> void:
	if OS.has_feature("studio_ar") or OS.has_feature("studio_en"):
		_lang = LANG_AR if OS.has_feature("studio_ar") else LANG_EN
		_loaded = true
	if is_en():
		if _english == null:
			_english = Translation.new()
			_english.locale = LANG_EN
			for key in AR_TO_EN:
				_english.add_message(key, AR_TO_EN[key])
			TranslationServer.add_translation(_english)
		TranslationServer.set_locale(LANG_EN)
	elif _english != null:
		TranslationServer.remove_translation(_english)
		_english = null
