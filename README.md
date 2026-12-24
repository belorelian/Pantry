# Pantry

Shows what you can cook from what's in your bags in World of Warcraft: Forever, assuming you only buy the cheap vendor ingredients.

You have the meat and the fish. Pantry tells you which recipes that covers, and which spices, flour or milk you still need to buy.

## What it shows

- **Ready to cook:** you have all the farmed ingredients. It lists how many you can make and what to buy.
- **Almost there:** you have at least half of what one craft needs.
- **Not learned yet:** recipes your ingredients would suit, once you've learned them.
- **Vendor goods only:** recipes that need nothing farmed. Off by default.

It also tells you in chat when you can cook something new. At a vendor that sells what you're missing, a **Buy** button gets it for you.

Pantry counts your bags only, not your bank.

## Install

1. On this page, click **Code > Download ZIP** and unzip it.
2. Rename the folder from `Pantry-main` to `Pantry`. The game won't find the addon otherwise.
3. Move it to `World of Warcraft\_forever_\Interface\AddOns\`, so that you have `AddOns\Pantry\Pantry.toc`.
4. Restart the game completely and tick **Pantry** in the AddOns list on the character screen.

Then open your Cooking window once, so Pantry can learn your recipes.

## Commands

| Command | What it does |
| --- | --- |
| `/pantry` | Show or hide the window |
| `/pantry scan` | Read your recipes again, with the Cooking window open |
| `/pantry notify` | Turn the chat messages on or off |
| `/pantry vendor <item>` | Switch an item between vendor and farmed |
| `/pantry scale 1.2` | Resize the window, from 0.6 to 2 |
| `/pantry minimap` | Show or hide the minimap button |
| `/pantry reset` | Forget this character's recipes |
| `/pantry help` | List the commands in game |

Pantry knows the common vendor ingredients and learns more each time you open a vendor. If it gets one wrong, fix it with `/pantry vendor`.

## Bugs and ideas

I made this for myself and use it in my own game, so there may be rough edges. If something breaks or you have an idea, open an issue and tell me what you were doing, plus any error text.

## Licence

[MIT](LICENSE). Version history: [CHANGELOG.md](CHANGELOG.md).
