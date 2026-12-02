# Furniture Hates You

A 3D showroom survival game built with Godot 4.7. Cross a wide, winding furniture
course, avoid animated furniture, and climb through five raised showroom lanes.

## Controls

- **WASD** — move
- **Space** — jump
- **Left Shift** — sneak
- **F** — open the emote wheel; point at an emote and release
- **Esc** — pause or resume

The showroom is a 64 x 105 m hall with tall outer walls and five stepped terraces
(0, 2, 4, 6 and 8 m) themed as departments: living, kitchen & dining, bedrooms,
office & kids, and warehouse & checkout. Stairs and ramps (with exact wedge colliders and
handrails) connect the terraces, tall storage shelves split every floor into a zig-zag
labyrinth, and a yellow customer path with floor arrows leads to the emergency exit.
Rugs, sofas, beds, kitchens, desks, bookcases, lamps, plants, price tags, banners and
windows give each department a furniture-store feel.

Furniture enemies hide among identical-looking showroom pieces. They see (line of sight),
hear (sneaking with Left Shift is quieter), path-find around shelves and give up when they
lose you. Checkpoint flags turn green when activated; taking a hit returns you to the
latest flag and resets the attacking furniture. Reach the green emergency exit on the
top floor to win.
