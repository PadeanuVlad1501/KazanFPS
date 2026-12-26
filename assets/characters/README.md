# Original operator visual

Procedural original KazanFPS helmeted humans, all geometry authored in
`operator_visual.gd` from colored box primitives. No downloaded meshes, textures,
skeletons, shaders, game assets or Blender. Six batched meshes, 336 triangles
per player; player/team body colors use vertex colors and a shared material
within each character. Only the player's existing body cull layer is used.

Idle, walk, sprint, crouch, slide and air poses follow the existing physics
state. They do not modify hitboxes, weapon damage, movement settings or aim.
Poses are simple rigid-limb approximations, not motion capture or foot IK.
Hardware rendering and readability in the final arena still need playtesting.
