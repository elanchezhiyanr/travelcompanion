enum DoodleWords {
    static let prompts = """
    airplane|airport|luggage|backpack|passport|suitcase|taxi|auto rickshaw|train|tram
    bus|scooter|bicycle|ferry|houseboat|sailboat|canoe|kayak|submarine|helicopter
    balloon basket|parachute|ticket|boarding gate|railway track|traffic light|zebra crossing|toll booth|milepost|bus stop
    lighthouse|windmill|bridge|tunnel|pier|harbour|dock|footpath|roundabout|escalator
    elevator|cable car|rope bridge|road map|compass|binoculars|camera|tent|sleeping bag|campfire
    mountain|waterfall|river|lake|desert|island|beach|sand dune|cave|volcano
    forest|rainforest|cliff|valley|iceberg|glacier|hill|oasis|rice field|tea garden
    temple|mosque|church|palace|castle|fort|pagoda|stepwell|museum|library
    aquarium|zoo|bakery|market|school|playground|bus depot|farm|barn|greenhouse
    skyscraper|treehouse|igloo|cottage|courtyard|balcony|garden|pond|fountain|water tank
    dosa|idli|samosa|jalebi|ladoo|chapati|paratha|kulfi|chai|lassi
    coconut|mango|banana|papaya|pineapple|watermelon|pomegranate|guava|orange|lychee
    strawberry|grape|apple|pear|peach|plum|cherry|lemon|lime|fig
    carrot|potato|onion|garlic|ginger|cucumber|tomato|pumpkin|peas|spinach
    broccoli|cauliflower|mushroom|aubergine|okra|radish|beetroot|chilli|sweetcorn|cabbage
    sandwich|toast|pancake|waffle|omelette|dumpling|noodles|pizza|taco|burger
    pretzel|croissant|doughnut|cupcake|biscuit|ice cream|popcorn|chocolate|birthday cake|jam jar
    milkshake|juice box|water bottle|teapot|tea bag|coffee pot|soup bowl|rice bowl|lunchbox|spice jar
    elephant|tiger|lion|leopard|giraffe|zebra|rhino|hippo|monkey|gorilla
    panda|koala|kangaroo|camel|horse|donkey|goat|sheep|cow|buffalo
    dog|cat|rabbit|squirrel|hamster|mouse|porcupine|hedgehog|otter|beaver
    fox|wolf|bear|deer|moose|reindeer|pig|boar|raccoon|badger
    peacock|parrot|owl|eagle|sparrow|pigeon|crow|flamingo|penguin|ostrich
    duck|swan|goose|chicken|rooster|woodpecker|toucan|pelican|kingfisher|seagull
    shark|whale|dolphin|octopus|squid|seahorse|jellyfish|starfish|crab|lobster
    shrimp|clownfish|goldfish|stingray|seal|walrus|turtle|crocodile|frog|lizard
    chameleon|gecko|snake|snail|slug|butterfly|moth|dragonfly|ladybird|bee
    ant|beetle|grasshopper|cricket|mosquito|fly|caterpillar|spider|scorpion|earthworm
    umbrella|raincoat|boots|socks|sandal|shoe|glove|scarf|hat|helmet
    sunglasses|watch|ring|necklace|bangle|earring|sari|kurta|turban|apron
    sewing machine|needle|thread|button|zipper|safety pin|tape measure|fabric roll|clothes peg|washing line
    comb|hairbrush|toothbrush|toothpaste|soap|towel|mirror|bucket|broom|dustpan
    mop|vacuum|washing machine|ceiling fan|table fan|lamp|torch|candle|matchbox|doorbell
    desk|chair|stool|bed|pillow|blanket|sofa|bookshelf|cupboard|drawer
    padlock|key|door|window|curtain|doormat|letterbox|fence|gate|ladder
    pencil|pen|crayon|paintbrush|palette|notebook|envelope|stamp|ruler|scissors
    eraser|stapler|paper clip|glue stick|magnifying glass|calculator|blackboard|chalk|globe|calendar
    fork|spoon|knife|chopsticks|plate|mug|glass|strainer|kettle|frying pan
    rolling pin|pressure cooker|tawa|mortar|ladle|peeler|grater|oven|stove|fridge
    flowerpot|watering can|garden hose|shovel|rake|wheelbarrow|seedling|sunflower|lotus|marigold
    rose|tulip|daisy|cactus|bamboo|palm tree|banana tree|pine tree|fallen leaf|acorn
    kite|carrom board|cricket bat|wicket|football|basketball|tennis racket|shuttlecock|jump rope|hula hoop
    bowling pin|skateboard|roller skates|surfboard|snowboard|sled|diving mask|trophy|medal|whistle
    drum|tabla|flute|guitar|violin|piano|trumpet|sitar|tambourine|harmonica
    microphone|speaker|headphones|radio|television|remote control|phone|keyboard|computer mouse|robot
    toy car|teddy bear|doll|puppet|spinning top|jigsaw|dice|domino|chessboard|playing card
    balloon|gift box|party hat|paper plane|paper boat|pinwheel|soap bubbles|fireworks|rangoli|diya
    rainbow|sunrise|sunset|cloud|rain|snowflake|thunderstorm|lightning|moon|star
    comet|planet|rocket|satellite|telescope|astronaut|snowman|sun|icicle|puddle
    juggling|swimming|skipping|dancing|running|rowing|fishing|cycling|climbing|skating
    surfing|skiing|sweeping|gardening|painting|reading|knitting|sewing|drumming|singing
    """
    .split(whereSeparator: { $0 == "|" || $0.isNewline })
    .map(String.init)
}
