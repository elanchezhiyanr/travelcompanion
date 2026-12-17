import Foundation

public struct KnowMeQuestion: Codable, Sendable, Equatable {
    public let text: String
    public let options: [String]

    public init(text: String, options: [String]) {
        self.text = text
        self.options = options
    }

    static func deck(for variant: String) -> [Self] {
        switch variant {
        case "ours": []
        case "habits": habits
        case "deep": deep
        default: thisOrThat
        }
    }

    private static func questions(_ rows: String) -> [Self] {
        rows.split(separator: "\n").compactMap { row in
            let fields = row.split(separator: "|").map(String.init)
            return fields.first.map { Self(text: $0, options: Array(fields.dropFirst())) }
        }
    }

    private static let thisOrThat: [Self] = {
        let pairs = """
        Window seat|Aisle seat
        Sunrise walk|Sunset walk
        Train ride|Ferry ride
        Beach day|Hill walk
        Museum|Aquarium
        Souvenir magnet|Postcard
        Chai|Coffee
        Idli|Poha
        Mango|Pineapple
        Dosa|Paratha
        City break|Village stay
        Lakeside cabin|Seaside cottage
        Pani puri|Bhel puri
        Paperback|Audiobook
        Road trip|Night train
        Trail map|Local guide
        Spicy soup|Mild soup
        Bus tour|Bike tour
        Rainy afternoon|Windy afternoon
        Coconut water|Lime soda
        Sweet popcorn|Salty popcorn
        Castle|Lighthouse
        Art gallery|History museum
        Board game|Jigsaw puzzle
        Sandcastle|Kite flying
        Badminton|Table tennis
        Picnic blanket|Picnic table
        Hill station|Island
        Mountains|Desert
        Tea garden|Apple orchard
        Jaipur|Kochi
        Kyoto|Lisbon
        River crossing|Mountain tunnel
        Early check-in|Late checkout
        Pool|Water park
        Flower garden|Butterfly garden
        Street market|Bookshop
        Hotel breakfast|Bakery breakfast
        Masala peanuts|Roasted corn
        Gulab jamun|Jalebi
        Sorbet|Ice cream
        Toast|Pancakes
        Apple pie|Banana bread
        Card game|Word game
        Sketchbook|Camera
        Pencil drawing|Watercolour
        Stargazing|Birdwatching
        Homemade playlist|Local radio
        Long scarf|Warm hat
        Backpack|Wheeled suitcase
        Hat|Umbrella
        Barefoot on grass|Barefoot on sand
        Mugs|Small cups
        Chess|Carrom
        Tent|Treehouse
        Hammock|Swing
        Roller skating|Scooter ride
        Comic|Short story
        Mystery|Comedy
        Outdoor cinema|Indoor cinema
        Dance show|Puppet show
        Drum|Flute
        Singing|Dancing
        Yoga|Stretching
        Fruit bowl|Fruit smoothie
        Roti|Rice
        Lemon pickle|Mango pickle
        Samosa|Kachori
        Sweet lassi|Salted lassi
        Kulfi|Falooda
        Noodles|Dumplings
        Hummus|Guacamole
        Broccoli|Green beans
        Strawberries|Grapes
        Crispy edges|Soft centre
        Picnic lunch|Café lunch
        Reusable bottle|Travel mug
        Tide pools|Waterfall
        Forest trail|Boardwalk
        Dawn in the desert|Dusk on the coast
        Little bridge|Big tunnel
        Hot springs|Cool stream
        Houseboat|Sleeper train
        Mumbai|Delhi
        Singapore|Seoul
        Rome|Athens
        Cape Town|Nairobi
        Sydney|Auckland
        Pondicherry|Goa
        Shillong|Munnar
        Handwritten note|Voice message
        Group photo|Candid photo
        Travel journal|Photo album
        Folded map|Globe
        Full itinerary|Open afternoon
        New place|Favourite spot
        First in line|Last to leave
        Quiet café|Busy food hall
        Window shopping|Trying things on
        Bargain hunt|Fixed-price shop
        Packing cubes|Packing rolls
        Colourful socks|Patterned scarf
        Soft cushion|Warm blanket
        Quiet corner|Seat in the middle
        Film at home|Film at the cinema
        Podcast|Music playlist
        Sudoku|Crossword
        Paper plane|Paper boat
        Indoor plants|Outdoor garden
        Tulips|Marigolds
        Tiger|Elephant
        Sea turtle|Penguin
        Parrot|Peacock
        Squirrel|Rabbit
        Sunrise photo|Moonrise photo
        Morning market|Evening market
        Neighbourhood walk|Nature trail
        Fresh paint smell|Fresh bread smell
        Watercolour postcard|Ink postcard
        Balcony breakfast|Garden breakfast
        """
        let cityNames: Set<String> = ["Kochi", "Lisbon", "Delhi", "Seoul", "Athens", "Nairobi", "Auckland", "Goa", "Munnar"]
        return pairs.split(separator: "\n").map { row in
            let options = row.split(separator: "|").map(String.init)
            let second = options[1]
            let conjunction = cityNames.contains(second) ? second : second.prefix(1).lowercased() + second.dropFirst()
            return Self(text: "\(options[0]) or \(conjunction)?", options: options)
        }
    }()

    private static let habits = questions("""
    What do you pack first?|Clothes|Chargers|Snacks
    When do you check in for a flight?|As soon as it opens|The night before|At the airport
    How do you remember a new place?|Photos|Notes|A map pin
    What do you look for first at a station?|Platform|Food stall|Seat
    What's usually in your day bag?|Water bottle|Book|Extra layer|Snacks
    How do you choose a seat on a train?|By the window|Near the door|With my group
    What do you reach for on a long ride?|Headphones|A book|A snack|Neck pillow
    What's your usual airport pace?|Straight to the gate|Browse the shops|Find something to eat
    How do you get ready for an early start?|Lay things out the night before|Set extra alarms|Go to bed early
    What do you check before leaving home?|Keys|Weather|Battery|Wallet
    What do you save on your phone for a trip?|Offline map|Playlist|Tickets|Books
    How do you fill a queue?|Chat|People-watch|Read|Play a game
    What do you do first at a hotel?|Unpack|Look out the window|Wash up|Test the bed
    What does your suitcase usually have?|Spare room|Just enough room|A tight squeeze
    What makes you stop while walking?|A food stall|An interesting building|A good view|A bookshop
    Whom do you ask for directions?|A shopkeeper|Another traveller|Station staff
    How do you pick a restaurant in a new place?|Follow a recommendation|Look at the menu|See what's busy
    How do you eat a dosa?|Start at the edge|Start in the middle|Share pieces
    What goes next to your idli?|Coconut chutney|Sambar|Podi
    What do you add to your chai?|Ginger|Cardamom|Nothing extra
    What's your usual road trip snack?|Fruit|Namkeen|Crackers|Nuts
    How do you cool down after a spicy bite?|Yogurt|Rice|A cold drink
    When do you read a menu?|Before I go|As soon as I sit|After the others choose
    What do you open first in a snack box?|Something salty|Something sweet|Something crunchy
    How do you share a plate?|Divide it first|Take turns|Let everyone reach in
    Which meal do you plan ahead?|Breakfast|Lunch|Dinner
    What do you do with leftover rice?|Fry it|Mix it with yogurt|Warm it as it is
    What do you bring to a picnic?|Drinks|Something savoury|Something sweet|Fruit
    How do you start a mango?|Slice it|Peel it|Cut a grid in each cheek
    What do you order when you can't decide?|My usual|The house special|What a friend picks
    How do you flavour popcorn?|Salt|Butter|Spices|Nothing
    What do you eat first at a buffet?|Something familiar|Something new|Dessert
    What do you offer someone who comes over?|Tea|Water|A snack
    What makes a good first breakfast on holiday?|A local dish|Fresh fruit|Something familiar
    How do you tackle a messy bag?|Empty it out|Sort one pocket at a time|Only find what I need
    Where do your keys usually live?|A hook|A bag pocket|A bowl
    What do you do when it rains unexpectedly?|Find cover|Keep walking|Buy an umbrella
    How do you choose what to wear?|Check the weather|Grab a favourite|Pick by colour
    What do you usually forget to pack?|Socks|Toothbrush|Charger|Nothing
    When do you water plants?|Morning|Evening|When the soil looks dry
    What gets done first on a free morning?|Breakfast|A walk|A small chore|More sleep
    How do you make a shopping list?|Paper|Phone|In my head
    What do you read first when opening a book?|First page|Back cover|Contents
    Where do you leave a bookmark?|Just before a new chapter|Where I stopped|A little earlier
    What do you do with spare change?|Keep it in a pouch|Put it in a jar|Spend it first
    How do you find a lost item?|Retrace my steps|Ask someone|Tidy the room
    What do you listen to while cooking?|Music|A podcast|The kitchen sounds
    What do you use to remember a birthday?|Calendar|A note|Memory
    When do you charge your phone?|Overnight|Before leaving|When the battery gets low
    How do you organise photos?|Albums|Favourites|Just by date
    What do you choose first at a bakery?|Bread|Pastry|Biscuit
    How do you wind down after a busy day?|Read|Walk|Call someone|Sit quietly
    How do you first try a new hobby?|Video|Class|Ask someone|Try it myself
    What gets done during your shortest break?|Stretch|Get water|Step outside|Close my eyes
    How do you choose music with other people?|Take turns|Play a shared list|Ask someone to choose
    What do you bring on a short walk?|Phone|Water|A friend|Just my keys
    How do you use an extra half hour at home?|Read|Tidy|Nap|Make a snack
    What do you do on a slow evening away?|Explore nearby|Play a game|Call home|Sleep early
    How do you pick a route for a walk?|Shortest|Greenest|Most familiar|Somewhere new
    When do you open a souvenir you bought?|As soon as I get it|Back at the hotel|At home
    What do you keep from a trip?|Tickets|Photos|Small souvenirs|A journal
    What's your first move when plans change?|Find an alternative|Take a break|Ask the group
    What do you look for in a travel jacket?|Pockets|Warmth|Easy to pack
    Which pair of shoes goes in the bag?|Sneakers|Sandals|Walking boots
    How do you choose a piece of fruit at a stall?|Smell|Colour|Ask the seller
    When do you stop at a roadside stall?|When I'm hungry|When it looks interesting|When the group stops
    How do you keep track of game rules?|Read them first|Ask someone|Learn by playing
    What do you notice first in a room?|Light|Sound|Where to sit
    Where do you sit at a family meal?|My usual place|By whoever arrives first|Where there's room
    What do you plan for a day at the beach?|Swimming|Walking|A shaded spot|A picnic
    How do you dress for cool mornings?|One warm layer|Several thin layers|A scarf or shawl
    How do you fold a large map?|Follow the old creases|Make a new fold|Ask for help
    How do you pick a postcard?|Best view|Funniest picture|Closest to where I am
    What do you do with books you finish?|Keep them|Lend them|Give them away
    How do you prefer to learn a few words in a new language?|Listen|Read the words|Practise with someone
    How do you keep an umbrella handy?|In my bag|By the door|In the car
    What do you do first at a park?|Find a bench|Look for a path|See what's in bloom
    What do you pick on a rainy afternoon?|A puzzle|A film|A hot drink|A book
    How do you handle a noisy journey?|Earphones|Move seats|Tune it out
    What do you do when the power goes out?|Find a torch|Check outside|Gather everyone
    How do you celebrate finishing a big chore?|Have a snack|Rest|Tell someone|Start something fun
    What do you look at on a car ride?|Houses|Trees|Signs|The sky
    What would you do with an hour at a station?|Walk the platforms|Browse stalls|Sit with a drink
    What's your first move at a family party?|Greet everyone|Help set up|Find the food
    How do you open a wrapped gift?|Carefully at the tape|Tear from a corner|Hand it over to a helper
    What do you try first at a new café?|A hot drink|A local snack|A dessert
    Where do you tap to focus when taking a photo?|A face|The main object|The brightest area
    What makes you pick up a book?|Title|Cover|Recommendation
    What do you do when a favourite song starts?|Hum along|Turn it up|Tap the beat
    How do you pick a gift for a friend?|Ask them|Remember something they said|Browse until I see it
    What do you do first with a new notebook?|Write my name|Plan the first page|Start in the middle
    What do you like to keep beside your bed?|Water|Book|Clock|Lamp
    How do you make a room feel cosy?|Softer lighting|A blanket|Quiet music
    How do you usually say thank you?|In person|A message|A note|A small gift
    Which sight gets your first photo on a trip?|The view|The food|The group|The ride
    What do you do after a long walk?|Stretch|Sit down|Get a drink|Take a shower
    What makes you check the time?|An appointment|Feeling hungry|Getting tired|The sun going down
    How do you organise your spices?|By use|Alphabetically|By jar size|Where they fit
    What do you do first at a fruit market?|Check prices|See what's in season|Taste a sample
    How do you choose a table at a café?|By the window|In a quiet corner|Outdoors|Near the counter
    """)

    private static let deep = questions("""
    What makes a place feel like home?|Familiar people|Familiar food|A quiet corner
    What do you hope to remember about this year?|A person|Something I learned|A place we went
    What makes a day off feel well spent?|Resting|Making something|Seeing someone
    What feels best after solving a tricky problem?|Relief|Pride|Sharing the answer
    What sort of kindness stays with you?|Being listened to|Small practical help|Being remembered
    What would you most like to teach someone?|A recipe|A craft|A game|A language
    What makes a gift feel personal?|A handwritten note|A shared memory|Knowing what I use
    What kind of compliment stays with you?|I helped someone|I made something good|I stuck with it
    What would you like more time for?|Being outdoors|Getting creative|Being with people
    What helps when you feel out of place?|A familiar face|A clear plan|A quiet moment
    What makes a trip worth repeating?|Good company|Beautiful scenery|Food I loved
    What makes you feel welcome?|A warm greeting|An invitation to join|Someone remembering my name
    What brings back a trip most vividly?|A smell|A song|A photograph|A meal
    What do you look forward to at a reunion?|Old stories|Shared food|Seeing how people have changed
    What sort of place makes you feel calm?|By water|Under trees|Inside a quiet room
    What makes you want to try something difficult?|A clear goal|A friend joining|Curiosity
    What do you value most when learning something new?|Time to practise|A patient teacher|Room to make mistakes
    Where would you spend a season if you could?|A coastal town|A mountain village|A busy city|Near family
    What do you appreciate when someone gives advice?|A simple example|A question to consider|A practical first step
    What do you want a visitor to remember about your home?|The people|The food|The welcome
    Which feeling would you pack for every trip?|Curiosity|Calm|Courage
    What do you most enjoy about meeting someone new?|Their stories|Their sense of humour|Their ideas
    What makes a long conversation memorable?|Laughing together|Feeling understood|Learning something
    What would make a perfect shared afternoon?|Cooking together|Exploring outdoors|Playing games|Making something
    What do you enjoy showing a visitor?|A favourite view|A neighbourhood shop|A local snack spot
    What do you hope to be better at next year?|Speaking up|Being patient|Making time|Trying new things
    What makes an ordinary meal feel special?|Good company|A favourite dish|Eating slowly
    What is most satisfying about making something?|Getting started|Seeing it take shape|Giving it away
    What makes a group feel close?|Shared routines|Shared stories|Showing up for each other
    What do you enjoy collecting memories of?|Meals|People|Landscapes|Funny moments
    What sort of question makes you light up?|What are you making?|Where would you go?|What are you reading?
    What do you discover about yourself on a trip?|What I miss|What interests me|How I adapt
    Which would you miss most about your neighbourhood?|People|Familiar walks|Favourite shops
    What makes a story worth retelling?|It's funny|It surprised me|It explains something about us
    What helps you make a decision you feel good about?|Thinking it through|Talking it over|Trying a small step
    What makes a celebration feel right?|Everyone is welcome|There is time to talk|It feels personal
    Where do you feel most like yourself?|At home|Outdoors|With close friends|Making something
    What would you like to capture in a family album?|Ordinary days|Big celebrations|Places we lived
    How would you like to spend time with someone you rarely see?|Walk together|Share a meal|Do a small project
    What feels like a fresh start?|A cleared desk|A new route|An open morning
    What do you most trust in a teammate?|Follow-through|Honesty|Patience
    What makes a good travel companion?|Flexibility|Curiosity|A good sense of direction|A sense of humour
    What would you leave in a time capsule?|A letter|A small object|A photo|A recipe
    What would you most enjoy restoring?|An old bike|A family photo|A garden|A book
    What is worth slowing down for?|A conversation|A beautiful view|Something freshly cooked
    What would you put on the first page of a family cookbook?|An everyday staple|A festive dish|A childhood snack
    Which skill would make everyday life more fun?|Drawing|Playing music|Baking|Telling stories
    What feels good to share with neighbours?|Food|Tools|Garden produce|News
    Which place would you like to see change through the seasons?|A forest|A riverbank|A city square|A garden
    What do you learn most easily from?|A good example|A conversation|Doing it myself
    What would you like to understand better about your hometown?|Its history|Its languages|Its geography
    What makes travel feel adventurous?|A new route|A local invitation|Having no fixed plan
    What would you enjoy doing with a younger relative?|Playing outdoors|Reading together|Making a snack|Drawing
    What would you ask an older relative about?|Their school days|Their travels|Their favourite meals|Their friends
    What helps you stay curious?|Trying unfamiliar things|Asking people questions|Reading widely
    What deserves an unhurried morning?|Talking with family|Walking somewhere pretty|Cooking breakfast
    What would make a good tradition to start?|A regular meal together|A yearly photo|A shared outing
    What do you most enjoy revisiting?|A home video|An old letter|A favourite book
    Where would you most like to watch the sunrise?|From a hill|By the sea|From my own window
    Which part of a new language would you like to learn first?|Greetings|Food words|A song
    Which memory would you most like to draw?|A family celebration|A holiday view|A funny everyday moment
    What makes a room feel peaceful?|Natural light|Quiet|Space for everyone
    What would you like to discover along a familiar street?|A small garden|A new café|A bit of its history
    What would you like to know about your childhood self?|What made me laugh|What I liked to make|Where I wanted to go
    What makes a new plan exciting?|The people joining|Imagining the details|Leaving room for surprises
    What feels most rewarding to finish?|A handmade gift|A long book|A difficult walk|A shared project
    What kind of good news do you most enjoy sharing?|Someone's achievement|A plan coming together|A small happy discovery
    What makes you want to return to a book?|The characters|The way it sounds|The feeling it gives me
    What sort of place would you like to sketch from life?|A market|A quiet garden|A railway station|A harbour
    What keeps a difficult task enjoyable?|A break outside|Company|Seeing progress
    What do you most enjoy hearing from a distant friend?|Everyday details|Their latest plans|Something funny
    What makes a group project feel like a success?|Everyone contributed|We learned something|We enjoyed it
    What would you like to do better at family gatherings?|Listen to stories|Include quieter people|Help in the kitchen
    What would make a good evening ritual?|A cup of tea|A few pages of a book|A chat|A short walk
    Which reminder would you put on your desk?|Take your time|Ask for help|Stay curious|Make room for fun
    What helps you feel ready for a change?|Knowing the first step|Talking to someone|Giving myself time
    What do you like to notice on a familiar walk?|Changing leaves|People's gardens|Shops opening|The light
    What would you most enjoy passing on as a keepsake?|A recipe book|A photo album|Something handmade
    What's the nicest way to be welcomed after a long trip?|A hug|A favourite meal|A quiet place to rest
    What do you hope people feel when they spend time with you?|Relaxed|Included|Cheered up|Understood
    """)
}
