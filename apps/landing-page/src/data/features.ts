import {
    BarCode02Icon,
    Camera01Icon,
    Coins01Icon,
    Image01Icon,
    Invoice01Icon,
    Pdf01Icon,
    SecurityCheckIcon,
    Sun03Icon,
    Ticket01Icon,
    UserGroupIcon,
    Atm01Icon,
    CreditCardIcon,
    Wallet01Icon,
    GameController01Icon,
    AirplaneModeIcon,
    SmartPhone01Icon,
    Award01Icon,
    PuzzleIcon,
    Infinity01Icon
} from "@hugeicons/core-free-icons";

export type Icon = typeof Ticket01Icon;

export type Feature = {
    slug: string;
    name: string;
    href: string;
    icon: Icon;
    tagline: string;
    summary: string;
    highlights: { icon: Icon; title: string; copy: string }[];
};

export const features: Feature[] = [
    {
        slug: "expense-tracker",
        name: "Expense tracker",
        href: "/features/expense-tracker/",
        icon: Invoice01Icon,
        tagline: "What the trip really cost, in rupees.",
        summary:
            "Card spends land in your home currency. Cash is priced at the rate you paid at the ATM, fees included. Split anything and settle up before the flight home.",
        highlights: [
            {
                icon: CreditCardIcon,
                title: "Card in rupees",
                copy: "Enter what your bank charged. That's final, no conversion needed."
            },
            {
                icon: Atm01Icon,
                title: "Cash at your ATM rate",
                copy: "Each cash expense uses the rate of the withdrawal it came from, oldest first."
            },
            {
                icon: UserGroupIcon,
                title: "Split and settle",
                copy: "Equally, exact amounts, shares or percent. Then the fewest payments to square up."
            },
            {
                icon: Coins01Icon,
                title: "Cash on hand",
                copy: "See how much of each currency is left and what it's worth at home."
            }
        ]
    },
    {
        slug: "boarding-passes",
        name: "Boarding passes",
        href: "/features/boarding-passes/",
        icon: Ticket01Icon,
        tagline: "Every boarding pass, ready at the gate.",
        summary:
            "Scan a paper or phone boarding pass, or import a screenshot, PDF or Wallet pass. See everything its barcode holds, show it at full brightness with one tap, or add it to Apple Wallet.",
        highlights: [
            {
                icon: Camera01Icon,
                title: "Scan any pass",
                copy: "PDF417, Aztec, QR and Data Matrix. Scan a whole family's passes in one go."
            },
            {
                icon: Image01Icon,
                title: "Import from anywhere",
                copy: "Screenshots, photos, airline PDFs, Wallet passes, or pasted barcode text."
            },
            {
                icon: BarCode02Icon,
                title: "Everything decoded",
                copy: "Seat, class, booking reference, ticket number, frequent flyer, baggage allowance and bag tags."
            },
            {
                icon: Sun03Icon,
                title: "Show at gate",
                copy: "A full-screen barcode at maximum brightness that won't let the screen lock."
            },
            {
                icon: Wallet01Icon,
                title: "Add to Apple Wallet",
                copy: "Put any scanned pass in Wallet, and update it when the gate or boarding time changes."
            },
            {
                icon: SecurityCheckIcon,
                title: "SSSS warning",
                copy: "Know before security if your pass is marked for additional screening."
            },
            {
                icon: Pdf01Icon,
                title: "Connections included",
                copy: "Multi-flight passes show each leg's seat, date and flight separately."
            }
        ]
    },
    {
        slug: "games",
        name: "Games",
        href: "/features/games/",
        icon: GameController01Icon,
        tagline: "Thirteen games for the long flight.",
        summary:
            "Board games, word games, drawing, a quiz about each other and a fast tray-table hockey. Play on one phone or link phones in airplane mode. Every match adds to a rivalry that carries over to the next trip.",
        highlights: [
            {
                icon: AirplaneModeIcon,
                title: "Made for airplane mode",
                copy: "Phones link over Wi-Fi or Bluetooth directly. No internet, no account."
            },
            {
                icon: SmartPhone01Icon,
                title: "One phone or several",
                copy: "Pass it around, lay it flat on the tray table, or each play on your own phone."
            },
            {
                icon: Award01Icon,
                title: "A rivalry that keeps going",
                copy: "Wins, streaks and a series for every trip. Pick up where you left off next time."
            },
            {
                icon: PuzzleIcon,
                title: "Play together",
                copy: "Know Me and Two Halves are about teamwork, not beating each other."
            },
            {
                icon: Infinity01Icon,
                title: "Never the same twice",
                copy: "New boards every match, and variants that open up the more you play."
            }
        ]
    }
];

export const featureBySlug = (slug: string) => features.find((feature) => feature.slug === slug)!;
