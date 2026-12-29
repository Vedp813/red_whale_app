import '../models/task_model.dart';

/// Deterministic offline-capable daily quest catalog mirrored identically with the FastAPI backend (`2026-01-01` epoch).
/// Guarantees `0ms` "Hold to Dive" reveals for first-time Guest explorers and outdoor users without signal!
class LocalQuestCatalog {
  static final DateTime _epochAnchor = DateTime.utc(2026, 1, 1);

  static String formatIsoLocalDate(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static TaskModel questForLocalDate([DateTime? localNow]) {
    final target = localNow ?? DateTime.now();
    final targetDayUtc = DateTime.utc(target.year, target.month, target.day);
    final diffDays = targetDayUtc.difference(_epochAnchor).inDays;
    final n = _entries.length;
    final idx = ((diffDays % n) + n) % n;
    final entry = _entries[idx];
    return TaskModel(
      taskId: entry.id,
      questDate: formatIsoLocalDate(target),
      task: entry.task,
      gentleTask: entry.gentleTask,
      globalWaveCount: 3,
      seedReflections: entry.seedReflections,
    );
  }

  static GlobalWavePulseModel fallbackWavePulse([DateTime? localNow]) {
    final q = questForLocalDate(localNow);
    return GlobalWavePulseModel(
      questDate: q.questDate,
      completedCount: q.seedReflections.length + 1,
      reflections: [
        for (int i = 0; i < q.seedReflections.length; i++)
          WaveReflectionItem(
            reflectionId: 'local_seed_${q.taskId}_$i',
            text: q.seedReflections[i],
            ripplesCount: 14 + (i * 5),
          ),
      ],
    );
  }

  static const List<_CatalogEntry> _entries = [
    _CatalogEntry(
      0,
      'Call an old friend or family member: Spend at least 10 minutes catching up via phone or video call. Reminisce about a shared memory or simply hear how their week is going.',
      'Send a warm voice note or text: Reach out to someone you care about with a two-sentence voice memo or text sharing a favorite memory of them.',
      [
        'Called my cousin after six months and we laughed within thirty seconds.',
        'Sent a voice note to my college roommate while making tea.',
        "Hearing my grandmother's voice slowed my whole evening down.",
      ],
    ),
    _CatalogEntry(
      1,
      'Unplugged nature walk: Take a 20-minute walk in a park or tree-lined street without headphones. Notice five living details — a leaf pattern, a bird call, shifting clouds.',
      'Window sky & sound pause: Sit comfortably by a window for 5 minutes with a warm drink and notice three subtle sounds and textures outside.',
      [
        'Left my earbuds at home and finally heard the wind through the oaks.',
        'Rainy outside so I watched raindrops race down the window with hot ginger tea.',
        'Spotted two hummingbirds hovering near a balcony planter.',
      ],
    ),
    _CatalogEntry(
      2,
      'Visit a new local corner: Step into a café, bakery, or small shop you usually walk past and try something simple you have never ordered before.',
      'Mindful kitchen tasting: Brew a tea, coffee, or spice blend at home slowly, paying full attention to its aroma, warmth, and first three sips.',
      [
        'Tried cardamom chai at the tiny bakery two blocks over — pure comfort.',
        'Brewed peppermint tea slowly without looking at a single screen.',
        'Chatted briefly with the baker about sourdough and walked home smiling.',
      ],
    ),
    _CatalogEntry(
      3,
      '15-minute breath sanctuary: Find a quiet bench or sunlit corner for 15 minutes of unhurried breath awareness, letting passing thoughts drift by like clouds.',
      '5-minute reclined belly breathing: Lie down or rest back comfortably, place one hand on your chest, and take 20 slow, unhurried breaths.',
      [
        'My shoulders dropped two inches by minute five.',
        'Used the gentle reclined breathing after a long shift — slept so peacefully.',
        'Amazing how loud silence feels at first, then how comforting.',
      ],
    ),
    _CatalogEntry(
      4,
      'Analog puzzle break: Solve a crossword, Sudoku, or paper logic puzzle with a pen instead of scrolling between tasks.',
      'Three-word memory sketch: Doodle a tiny object on your desk on scrap paper — no artistic pressure, just playful lines for 5 minutes.',
      [
        'Finished half a newspaper crossword over lunch and felt genuinely refreshed.',
        'Sketched my chipped coffee mug and noticed curves I never saw before.',
        'Way calmer than doomscrolling during my afternoon break.',
      ],
    ),
    _CatalogEntry(
      5,
      'Playful rhythm or melody: Spend 15 minutes playing an instrument, humming a new tune, or learning one short dance step just for the joy of movement.',
      'Eyes-closed full-song listen: Put on one instrumental piece from start to finish with your eyes closed, following a single instrument throughout.',
      [
        'Dusted off my acoustic guitar for three chords and my fingers remembered!',
        'Listened to a cello piece in the dark with eyes closed — goosebumps.',
        'Danced around the kitchen while pasta water boiled.',
      ],
    ),
    _CatalogEntry(
      6,
      'Lighten your space & give: Gather three clean items — books, jackets, or household goods — into a donation bag for a local shelter or neighbor.',
      'One-drawer calm reset: Clear and neatly arrange a single small drawer, nightstand, or backpack pocket right where you are.',
      [
        'Set aside two novels for the neighborhood little free library.',
        'Cleared my nightstand clutter in four minutes — instant visual peace.',
        "Passed along a warm fleece coat I hadn't worn all winter.",
      ],
    ),
    _CatalogEntry(
      7,
      'Specific gratitude note: Message someone you appreciate and name one specific moment where their kindness helped you.',
      'Private appreciation card: Write three sentences on paper thanking someone in your life — keep it or photograph it to send whenever ready.',
      [
        'Thanked a coworker who covered for me last month and it made her whole day.',
        'Wrote a thank-you note to my older sister.',
        'Small honest words carry so much weight.',
      ],
    ),
    _CatalogEntry(
      8,
      'Two-sentence field poem: Step outside for ten minutes and write a tiny two-sentence observation about the light, air, or street life around you.',
      'Cozy room haiku: Capture the quietest detail in your room right now — a lamp glow, rain on glass, a sleeping pet — in three short lines.',
      [
        'Wrote three lines about streetlights reflecting on wet pavement.',
        'Captured my cat curled up in a patch of afternoon sun.',
        'Writing tiny observations makes ordinary evenings feel cinematic.',
      ],
    ),
    _CatalogEntry(
      9,
      'Evening sky watch: Step outdoors after sunset for 10 minutes to trace the moon, planets, or shifting twilight gradient without checking your phone.',
      'Dim-light lantern wind-down: Turn off bright overhead lights for 15 minutes, sit beside a single soft lamp, and let your eyes rest.',
      [
        'Caught Venus shining right above the western roofline.',
        'Cloudy night here, so dimmed every room light and felt instant calm.',
        'Ten quiet minutes under the night sky puts tiny worries in perspective.',
      ],
    ),
    _CatalogEntry(
      10,
      'Gentle full-body stretch: Unroll a mat or towel for 15 minutes of slow yoga flows, neck rolls, and hamstring stretches.',
      'Seated shoulder & wrist release: Slowly roll your shoulders, stretch your wrists, and unclench your jaw while seated comfortably.',
      [
        "Didn't realize how tight my upper back was until the third stretch.",
        'Did the seated wrist and neck release right at my desk — huge relief.',
        'Slow breathing with gentle forward folds felt wonderful.',
      ],
    ),
    _CatalogEntry(
      11,
      'Curiosity rabbit-hole: Watch or read one short explainer on a natural phenomenon — ocean currents, fungi networks, or star formation — and jot one wonder.',
      'One curious question: Think of one everyday thing you take for granted (how clouds float, how whales sing) and read a 3-minute answer.',
      [
        'Learned humpback whale songs travel thousands of miles underwater!',
        'Read about bioluminescent deep-sea jellyfish — nature is unreal.',
        'Felt like being a curious kid in science class again.',
      ],
    ),
    _CatalogEntry(
      12,
      'Three genuine compliments: Offer three sincere, specific compliments today — to a barista, a neighbor, a friend, or a teammate.',
      'Kindness inward & outward: Write one kind truth to yourself and send one warm encouragement to a friend online.',
      [
        "Complimented the crossing guard's cheerful energy and got the biggest grin.",
        'Sent an encouraging note to a friend studying for exams.',
        'Looking for things to praise shifts your whole lens on people.',
      ],
    ),
    _CatalogEntry(
      13,
      'Neighborhood detour: Walk one block or path you have never taken before and notice an architectural detail, garden, or mural.',
      'Virtual street-view wander: Drop into a coastal village or mountain trail on a map for 5 minutes and notice the colors of a distant place.',
      [
        'Found a hidden mosaic staircase three streets from my apartment!',
        'Explored a tiny fishing harbor in Norway from bed while recovering from a cold.',
        'Novelty was hiding five minutes from my front door.',
      ],
    ),
    _CatalogEntry(
      14,
      'Unhurried shared break: Invite a coworker, classmate, or housemate for a 15-minute tea or walk where you focus completely on listening.',
      "Thoughtful check-in question: Ask someone close to you 'What has been giving you energy lately?' and listen warmly to their answer.",
      [
        'Had tea on the porch with my neighbor without phones on the table.',
        'Asked my partner what gave him energy this week — sparked a lovely talk.',
        'Listening without rushing to reply feels like a superpower.',
      ],
    ),
    _CatalogEntry(
      15,
      'Cook or assemble from scratch: Prepare a colorful meal or snack from a cuisine you love, savoring the chopping, sizzling, and plating.',
      'Artful simple plate: Arrange whatever snack or fruit you already have onto a clean plate nicely and eat it seated without screens.',
      [
        'Made lemon garlic pasta from scratch while listening to jazz.',
        'Sliced an apple with cinnamon on a real ceramic plate and ate offline.',
        'Cooking slowly turned dinner prep from a chore into therapy.',
      ],
    ),
    _CatalogEntry(
      16,
      'Tend something green: Water a houseplant, wipe dust off its leaves, repot an herb, or admire bark and moss on a nearby tree.',
      'Close-up nature texture: Look closely at a piece of fruit, a wooden tabletop grain, or a small leaf indoors for two quiet minutes.',
      [
        'Wiped the leaves on my pothos and spotted three tiny new shoots!',
        'Traced the rings in my wooden desk — decades of growth right there.',
        'Caring for plants quietly grounds my whole morning.',
      ],
    ),
    _CatalogEntry(
      17,
      '4-2-6 paced ocean breath: Step into fresh air and practice 5 minutes of ocean-wave breathing — inhale 4s, pause 2s, exhale slowly for 6s.',
      'Three-minute sigh reset: Wherever you are sitting, take 10 physiological sighs (double inhale through nose, long slow exhale).',
      [
        'That 6-second exhale melted my post-work tension right away.',
        'Did ten slow sighs before bed — heart rate noticeably calmed down.',
        'Simple breathwork works faster than anything else.',
      ],
    ),
    _CatalogEntry(
      18,
      'Paper book chapter: Read 15 pages of a physical book or long-form essay in a cozy chair with your phone placed in another room.',
      'Two offline pages: Read even two pages of a favorite book, poem, or magazine article slowly without checking notifications.',
      [
        'Leaving my phone in the hallway made reading feel effortless again.',
        'Read two poems before sleep instead of checking news.',
        "Got completely absorbed in a novel I'd left on the shelf for months.",
      ],
    ),
    _CatalogEntry(
      19,
      'Quiet helpfulness: Do one unannounced helpful act today — return a stray cart, hold a door patiently, or tidy a shared space.',
      'Digital kindness cleanup: Leave a thoughtful review for a small creator, author, or local spot you genuinely appreciate.',
      [
        'Tidied the shared office coffee station quietly before anyone arrived.',
        'Left a heartfelt review for our neighborhood noodle shop.',
        'Secret small kindnesses feel unexpectedly joyful.',
      ],
    ),
    _CatalogEntry(
      20,
      'Golden-hour light walk: Step outside during morning or late-afternoon light for 15 minutes and watch how shadows stretch across buildings and trees.',
      'Sunbeam or lamp warmth: Rest your hands in a patch of window sunlight or beside a warm mug for three peaceful minutes.',
      [
        'Caught golden hour hitting the brick buildings — warm amber everywhere.',
        'Overcast day, so held a hot ceramic mug with both hands in silence.',
        'Light changes everything when you actually pause to look.',
      ],
    ),
    _CatalogEntry(
      21,
      'Family story prompt: Ask an older relative or loved one a question about their younger years (e.g., their favorite childhood summer).',
      'Record a favorite memory: Write down one vivid childhood memory of your own — sights, smells, and sounds — so you never forget it.',
      [
        'My dad told me how he learned to ride a bicycle in 1978!',
        "Jotted down summers at my grandparents' porch with mango slices.",
        'Every person carries a whole library of stories waiting to be asked.',
      ],
    ),
    _CatalogEntry(
      22,
      "Five phrases in a new tongue: Learn how to say hello, thank you, beautiful day, water, and friend in a language you don't speak.",
      "One favorite word origin: Look up the etymology of a word you love (like 'serendipity' or 'halcyon') and savor its story.",
      [
        'Practiced five Japanese phrases aloud while walking home!',
        "Learned 'halcyon' comes from a mythical bird that calmed ocean waves.",
        'Learning tiny pieces of language wakes up a playful part of the brain.',
      ],
    ),
    _CatalogEntry(
      23,
      'Fresh-air motion: Go for a relaxed bike spin, brisk stroll, or stair climb that gets your heart beating gently in open air.',
      'Gentle ankle & spine wakeup: Stand or sit tall, circle your ankles ten times each way, and reach both arms overhead with a deep breath.',
      [
        'Took my bike along the river path for twenty breezy minutes.',
        'Stretched tall beside my bed during a rainy afternoon — felt great.',
        "Movement doesn't have to be intense to clear the fog.",
      ],
    ),
    _CatalogEntry(
      24,
      'Three tiny anchors of gratitude: Write down three ordinary things that went right today — warm water, a green light, a kind smile — and why.',
      'One good thing right now: Name one physical comfort you are experiencing in this exact second — a soft blanket, clean air, steady breath.',
      [
        "Grateful for clean rain, fresh laundry, and a friend's funny voice memo.",
        'Named the warmth of my wool socks after a chilly commute.',
        'Specific tiny gratitudes hit way deeper than generic ones.',
      ],
    ),
    _CatalogEntry(
      25,
      'Teach an imaginary student: Learn one crisp 5-minute concept in astronomy, history, or music and explain it out loud in your own words.',
      'Recall three cool facts: Quietly recall three favorite things you know about a topic you love without searching online.',
      [
        "Explained how tides follow the moon's orbit out loud while making toast!",
        'Recalled three facts about blue whales — their hearts weigh 400 pounds.',
        'Explaining an idea out loud shows you what really clicked.',
      ],
    ),
    _CatalogEntry(
      26,
      'Unexpected small treat: Pick up an extra mandarin, flower stem, pastry, or coffee for a friend, roommate, or colleague.',
      "Share a song that fits: Send one peaceful song to a friend with a short note saying 'Thought you might enjoy this today.'",
      [
        'Brought a warm croissant to my roommate and her face lit up.',
        'Shared an acoustic piano track with a friend having a busy week.',
        "Generosity costs pennies when it's thoughtful.",
      ],
    ),
    _CatalogEntry(
      27,
      "Beginner's hands: Try a tiny physical skill for 15 minutes — folding paper origami, juggling two oranges, whistling, or tying a sailor's knot.",
      'Non-dominant hand experiment: Brush your teeth, stir your drink, or write your name slowly using your non-dominant hand with full focus.',
      [
        'Folded a slightly crooked paper crane from a receipt and loved it!',
        'Wrote my name left-handed — total mindfulness because you have to focus.',
        'Being playful and clumsy at something new is freeing.',
      ],
    ),
    _CatalogEntry(
      28,
      'Soundtrack from afar: Listen to two songs from another country or era while sitting outside or walking, reading the translated lyrics.',
      'Ocean ambient escape: Close your eyes for 4 minutes listening to gentle rain or ocean surf, imagining waves rolling up a quiet shore.',
      [
        'Listened to Brazilian bossa nova on my evening walk — instant warmth.',
        'Four minutes of ocean surf sounds turned my bedroom into a sanctuary.',
        'Music carries whole worlds across borders.',
      ],
    ),
    _CatalogEntry(
      29,
      'Handcrafted token: Fold a bookmark, sketch a postcard, or braid a small cord — creating something tangible with your hands.',
      'Press a leaf or tidy one surface: Smooth and arrange your workspace or place a fallen leaf inside a favorite book.',
      [
        'Made a watercolor bookmark on scrap cardstock in ten minutes.',
        'Pressed a bright red maple leaf into my journal.',
        'Touching paper instead of glass feels grounding.',
      ],
    ),
    _CatalogEntry(
      30,
      'Observe local wildlife quietly: Sit still near trees, water, or a garden for 10 minutes watching birds, squirrels, or insects go about their day.',
      'Cloud & light drift: Watch clouds or tree branches sway outside your window for 4 unhurried minutes without naming or judging.',
      [
        'Watched a sparrow hop between puddles for ten peaceful minutes.',
        'Watched silver clouds drift past my fourth-floor window.',
        'The natural world moves at such a sane pace.',
      ],
    ),
    _CatalogEntry(
      31,
      '20-minute screen-free twilight: Put every screen on airplane mode for 20 minutes tonight — sit with soft music, tea, or quiet reflection.',
      '10-minute phone-down pause: Place your phone face-down across the room for 10 minutes right after completing this wave.',
      [
        'Best twenty minutes of my entire Tuesday.',
        'Put my phone across the room and actually heard the house settle.',
        'My mind stopped racing within minutes.',
      ],
    ),
    _CatalogEntry(
      32,
      'Friendly board or card round: Play a quick round of chess, cards, tic-tac-toe, or word association with someone nearby (or on paper).',
      'Alphabet calm game: Slowly name one peaceful ocean or nature word from A to Z (Anchor, Breeze, Coral…) at an unhurried pace.',
      [
        'Played two rounds of cards with my kid brother after dinner!',
        "Did the A-to-Z ocean words in bed and fell asleep around 'Q'.",
        'Playfulness is mindfulness in disguise.',
      ],
    ),
    _CatalogEntry(
      33,
      'Care package or pantry drop: Set aside non-perishable snacks, water, or toiletries for a community fridge, food bank, or person in need.',
      'Warm wish meditation: Spend 3 quiet minutes sending silent goodwill to three people — someone you love, a stranger you saw recently, and yourself.',
      [
        'Dropped canned soup and granola bars at our neighborhood pantry box.',
        'Practiced the three-person goodwill pause — left my chest feeling lighter.',
        'Connecting to something bigger than our to-do list changes everything.',
      ],
    ),
  ];
}

class _CatalogEntry {
  final int id;
  final String task;
  final String gentleTask;
  final List<String> seedReflections;

  const _CatalogEntry(
    this.id,
    this.task,
    this.gentleTask,
    this.seedReflections,
  );
}
