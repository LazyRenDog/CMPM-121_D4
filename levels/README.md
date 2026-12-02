# Levels

The game has three levels stored as text files.
Each level is a 48 x 48 grid, where each character represents one cell on the board.

## Tile Legend

| Character | Tile  | Description              |
|-----------|-------|--------------------------|
| .         | Floor | The dragon can move here |
| #         | Wall  | The dragon crashes here  |

## Available Levels

- Level 1 - Dragon's Lair: A simple open arena.
- Level 2 - Crystal Cave: An arena with two obstacles.
- Level 3 - Ancient Maze: A harder arena with four obstacles.

## Adding a New Level

1. Create a new .txt file inside the levels folder.
2. Make a grid with 48 rows and 48 columns.
3. Use dots for floors and hashtags for walls.
4. Keep walls around the outside of the board.
5. Keep the dragon's starting area clear.
6. Save the file and run deno task test.
