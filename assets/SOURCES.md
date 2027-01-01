# Sources des images et musiques

Images et musiques PixelLab, assemblées par `tools/build_art.py` (`art/pixellab/raw/` → `art/pixellab/out/`). Aucun nom de film ni d'acteur dans les prompts.
Total consommé : **208 générations** (solde 4 480,91 → 4 272,91), puis **37** pour l'interface et les armes du roi (solde → 4 235,91). `fx.png` et les bruitages ne viennent pas de PixelLab.

## Réglages communs

- `create_image_pixen` : `view=high top-down`, `detail=low detail`, contour « single color black outline » et `direction=east` pour les personnages, `lineless` pour les fonds.
- `animate_image_pixminimax` : 8 images (0 = image de départ `raw/<nom>_start.png` ou `_wide.png`), `view=high top-down`, `direction=east`. Marches `_walk2` : dernière image imposée = première.
- L'image de départ est déjà recolorée à la palette du projet. Après coup, chaque pixel des animations est ramené à la palette de cette image : ni scintillement, ni rouge chez l'ennemi.
- Images retenues, images d'impact et ancres : table `CHARS` de `tools/build_art.py`.

## Personnage de référence

`create_character` v3, 48 px, 2 générations, id `16675066-917f-4638-8dfa-0efc754a2bee` (`hoplite_v3_east.png`, `hoplite_v3_se.png`) :

> ancient greek hoplite warrior, bronze corinthian helmet covering the face with a tall bright crimson red horsehair crest from front to back, long crimson red cape on the back, bronze muscle breastplate, bare tanned legs with bronze greaves, left arm holding a very big round polished bronze shield in front of the torso covering chest and hip, right hand holding a short wooden spear upright close to the body with a small steel tip, stocky, chunky readable silhouette, large head, simple bold shapes

`hoplite_small` en est une réduction par édition, `king` et les trois variantes en dérivent.

## Images et animations

| Fichier brut | Outil | Taille | Graine | Coût | Identifiant | Prompt | Note |
|---|---|---|---|---|---|---|---|
| elephant | create_image_pixen | 132×132 | — | 1 | 0df21ae0-e91e-464c-981e-689d863d7653 | side view of a huge ancient war elephant facing right, trunk and tusks pointing to the right, dark grey blue skin, covered with dark indigo cloth caparison trimmed with pale gold, small square wooden war tower on its back, long bone white tusks with iron rings, four thick legs standing on the ground, chunky readable silhouette, simple bold shapes, game sprite | |
| hound | create_image_pixen | 44×32 | — | 1 | 126fce77-c0f5-4265-b4d6-2eb82fc74bc8 | side view of a fierce black war hound mastiff facing right, standing on four legs, dark indigo barding on its back, pale bone spiked collar, pale glowing eye, muscular chest, short tail, chunky readable silhouette, simple bold shapes, game sprite | |
| hoplite_small | edit_image_pixen | 36×36 | 7 | 1 | acb4ea99-a932-4316-b58f-69013ce6bdf3 | same warrior facing right, drawn smaller; his big round shield is turned so that its polished bronze outer face with a bright rim is visible as a full disc in front of his torso, spear held upright behind the shield |  |
| king_raw | edit_image_pixen | 44×44 | 7 | 1 | ec3df03a-bcfd-4164-846b-5a52a142e747 | same warrior facing right, now a king: the helmet crest is a tall wide fan set sideways across the helmet from ear to ear, longer flowing crimson cape down to the ground, big golden shoulder plate, shiny golden armour; his big round shield is turned so that its polished gold outer face with a bright rim is visible as a full disc in front of his torso | étape vers king_v2 |
| levy_raw | create_image_pixen | 36×36 | 3 | 1 | bd2e4bdc-b3b1-4f4c-be34-5dada6b33bb7 | ancient persian conscript foot soldier facing right, side view, dark indigo blue tunic and trousers, pale beige cloth turban, tan face, holding a brown wicker shield in front, short spear held upright, chunky readable silhouette, large head, simple bold shapes, game sprite, full body |  |
| archer_raw | create_image_pixen | 36×36 | 3 | 1 | d89d5952-506b-41f9-bf65-98013c011171 | ancient persian archer facing right, side view, long muted verdigris green hooded robe, shadowed face, holding a large curved bone coloured bow in front, quiver on the back, chunky readable silhouette, large head, simple bold shapes, game sprite, full body |  |
| mask_raw | create_image_pixen | 40×40 | 3 | 1 | b5209df3-b5d9-409d-92d0-d161e55629d1 | elite guard warrior facing right, side view, black and dark indigo hooded robe and scale armour, pale silver grimacing metal mask covering the face, one curved short sword in each hand pointing forward to the right, chunky readable silhouette, large head, simple bold shapes, game sprite, full body |  |
| alchemist_raw | create_image_pixen | 36×36 | 3 | 1 | f44c4951-4218-4988-a1d4-00f12746d036 | hunched old alchemist facing right, side view, bent back, long ragged bone white robe, long grey beard, bald head, holding in front a round dark clay pot with bright sickly green flame, chunky readable silhouette, large head, simple bold shapes, game sprite, full body |  |
| brute_raw | create_image_pixen | 60×60 | 3 | 1 | e24131b8-dd34-4c94-b2d2-4f9d8ed619f1 | hulking chained giant brute facing right, side view, bare grey skin, very broad shoulders and huge arms, small head in a dark iron mask, broken iron chains around the wrists and chest, dark indigo loincloth, holding one enormous dark iron cleaver blade in front, chunky readable silhouette, simple bold shapes, game sprite, full body |  |
| minotaur_raw | create_image_pixen | 64×64 | 3 | 1 | f8e46442-6dac-4f9b-a226-68d86c7e278d | minotaur, bull headed man standing upright facing right, side view, midnight blue shaggy fur, big bone white horns, muscular torso, hooves, verdigris bronze belt, holding a large double bladed axe with grey steel head in both hands in front, chunky readable silhouette, simple bold shapes, game sprite, full body |  |
| cyclops_raw | create_image_pixen | 116×116 | 3 | 1 | 059fd8f1-d0bd-41f3-a8b8-fba07fda9993 | gigantic one eyed cyclops giant facing right, side view, verdigris grey green skin, one single large pale yellow eye in the middle of the forehead, bald head with small horn, heavy belly, dark ragged hide loincloth, huge arms, holding a huge tree trunk club in the right hand, massive short legs, chunky readable silhouette, simple bold shapes, game sprite, full body | étape vers cyclops_v2 |
| godking_raw | create_image_pixen | 96×96 | 3 | 1 | 25cbad66-0979-49db-9bd2-f7db93fa9af6 | colossal tyrant god king standing facing right, side view, dark blue grey skin, tall spiked pale gold crown over a smooth stone face with glowing white eyes, bare chest draped with many pale gold chains, dark indigo long skirt with pale gold trim and long dark indigo cape, holding a tall pale gold sceptre topped with a sun disc upright in front, chunky readable silhouette, simple bold shapes, game sprite, full body |  |
| king_v2 | edit_image_pixen | 48×48 | 11 | 1 | 5cfaa380-50ad-4ca3-aa30-0ce1f1241f69 | make the crimson red helmet crest much taller, wider and thicker, a huge proud fan of red horsehair above the helmet, and make the crimson cape longer and wider, billowing behind him; the bronze helmet covers the whole face |  |
| cyclops_v2 | edit_image_pixen | départ | 11 | 1 | 261906dd-441f-407b-8d54-dfe30522aa4a | the head has only one single huge round pale yellow eye in the centre of the face above the nose, no other eyes; the whole head is the same grey green skin as the body |  |
| hoplite_walk | animate_image_pixminimax | départ | 5 | 2 | 3c7bd6f7-5202-4608-9f8d-81f574e6744e | marching forward in place, legs stepping in a steady looping walk cycle, the round shield stays held in front, the spear stays vertical, the cape sways a little, the head stays at the same height |  |
| hoplite_attack | animate_image_pixminimax | départ | 5 | 2 | c4d9f8f8-4ddf-4b30-86dc-6b7df712759f | lowers the spear to horizontal above the shield and thrusts it hard forward to the right in one fast stab, then pulls it back and raises the spear vertical again; feet stay planted, the shield stays in front |  |
| hoplite_death | animate_image_pixminimax | départ | 5 | 2 | b5570499-685b-4a94-9be1-df949db1b25a | is struck, drops the spear and falls backward to the left, ends lying flat and motionless on his back on the ground, the round shield lying on top of him |  |
| king_walk | animate_image_pixminimax | départ | 5 | 1 | 7d0f69a8-10d8-41b0-a4b9-299c0cfef525 | marching forward in place with a proud steady looping walk cycle, the round shield stays held in front, the spear stays vertical, the long cape sways, the head stays at the same height |  |
| levy_walk | animate_image_pixminimax | départ | 5 | 2 | 1de55dbe-b351-4a53-aed8-fbed38ef498c | walking forward in place, steady looping walk cycle, legs stepping, the shield stays in front, the spear stays upright, the head stays at the same height |  |
| archer_walk | animate_image_pixminimax | départ | 5 | 2 | 35da721c-d313-42ae-ad07-094aada29e92 | walking forward in place, steady looping walk cycle, legs stepping under the robe, holding the bow, the head stays at the same height |  |
| mask_walk | animate_image_pixminimax | départ | 5 | 1 | 387a3b0d-3b14-4f82-a23b-1ecbb961c51c | walking forward in place with a menacing steady looping walk cycle, legs stepping, both blades held ready, the head stays at the same height |  |
| alchemist_walk | animate_image_pixminimax | départ | 5 | 2 | 806c4177-1265-4e7b-853c-ae34d2dcc30b | shuffling forward in place, slow bent looping walk cycle, small steps under the robe, carrying the flaming pot in front, the head stays at the same height |  |
| hound_walk | animate_image_pixminimax | départ | 5 | 1 | 5a7854de-a30c-4506-9335-cc8e40f3075e | running fast in place to the right, looping gallop cycle, four legs stretching and gathering under the body, the head stays at the same height |  |
| brute_walk | animate_image_pixminimax | départ | 5 | 1 | c8c1cf76-c881-46a4-9aa1-fd916bb7f5d6 | walking forward in place, heavy slow looping walk cycle, big legs stepping, the huge blade held low, broken chains swinging, the head stays at the same height | rejeté : boucle imparfaite |
| minotaur_walk | animate_image_pixminimax | départ | 5 | 1 | bbd34657-f38f-44ba-a08f-1ca0fabbca64 | charging forward in place, powerful looping run cycle, hooves stepping, head lowered with the horns pointing to the right, the axe held in both hands | rejeté : boucle imparfaite |
| elephant_walk | animate_image_pixminimax | départ | 5 | 1 | 8e243453-309d-414f-98ea-e84f9eb9661d | walking forward in place, heavy slow looping walk cycle, all four legs stepping, trunk swinging gently, the back stays at the same height | rejeté : boucle imparfaite |
| cyclops_walk | animate_image_pixminimax | départ | 5 | 1 | 75452e43-6823-4bff-9675-201ca07a3246 | walking forward in place, heavy slow looping walk cycle, massive legs stepping, holding the tree trunk club, the head stays at the same height | rejeté : boucle imparfaite |
| godking_walk | animate_image_pixminimax | départ | 5 | 1 | 9d825711-871b-4e62-84b8-429c4908ab2e | walking forward in place with a slow majestic looping walk cycle, legs stepping under the skirt, the sceptre held upright, cape and gold chains swaying, the head stays at the same height | rejeté : boucle imparfaite |
| king_attack | animate_image_pixminimax | départ | 5 | 1 | 8ce9de65-0674-4156-a70d-d3552aadef66 | lowers the spear to horizontal above the shield and thrusts it hard forward to the right in one powerful stab, then pulls it back and raises the spear vertical again; feet stay planted, the shield stays in front | rejeté : lance coupée au bord |
| levy_attack | animate_image_pixminimax | départ | 5 | 2 | 3a674cf2-c839-4c6e-a825-a601a82a39c8 | lowers the spear to horizontal and thrusts it forward to the right in one fast stab, then pulls it back to the upright position; feet stay planted |  |
| archer_attack | animate_image_pixminimax | départ | 5 | 2 | 755fd93b-f8c4-461d-b7d6-21832be9b337 | raises the bow vertical in front, pulls the string back with one hand to the cheek with an arrow, aims slightly up to the right and releases, then lowers the bow back; feet stay planted |  |
| mask_attack | animate_image_pixminimax | départ | 5 | 1 | aec241a8-2457-49cb-a391-ba5ba6702416 | swings both curved blades in a fast crossing slash forward to the right, then returns to the ready stance; feet stay planted | rejeté : traînée coupée |
| alchemist_attack | animate_image_pixminimax | départ | 5 | 2 | f2735147-2373-4222-98b7-c2a6624329fa | lifts the flaming pot up over his head with both hands, leans back, then hurls the pot forward to the right with both arms, ends with empty hands; feet stay planted | rejeté : dos cambré |
| hound_attack | animate_image_pixminimax | départ | 5 | 1 | e7b28178-52db-4ed2-aaec-f0ca8d0e4566 | crouches then lunges forward to the right with jaws wide open and snaps a bite, then returns to standing; stays on the ground |  |
| brute_attack | animate_image_pixminimax | départ | 5 | 1 | 3bffdfbf-c464-42bc-bfa6-09af316a6017 | raises the enormous blade up high behind him, then sweeps it down in one huge wide arc forward to the right, then returns to the ready stance; feet stay planted |  |
| minotaur_attack | animate_image_pixminimax | départ | 5 | 1 | a4aa4a2b-734f-404a-bc5d-52450930a20f | raises the big axe over his head with both hands, then smashes it down forward to the right to the ground, then returns to the ready stance; feet stay planted |  |
| elephant_attack | animate_image_pixminimax | départ | 5 | 1 | 2cea0653-fb26-4d5f-9a8e-a6bbcb352e7b | rears its head and trunk up high, lifts both front legs, then stomps them down hard on the ground while swinging the tusks forward to the right, then returns to standing |  |
| cyclops_attack | animate_image_pixminimax | départ | 5 | 1 | 7cbcf5a2-b240-4fe7-bb30-53a82431a633 | raises the tree trunk club high over his head, then slams it down on the ground in front of him to the right, then returns to the standing pose; feet stay planted |  |
| godking_attack | animate_image_pixminimax | départ | 5 | 1 | ae9f1f99-d74b-4197-abdd-8dc2901e954f | raises the golden sceptre high above his head, the sun disc flashes with bright pale light, then points it forward to the right commanding, then returns to the standing pose; feet stay planted |  |
| king_death | animate_image_pixminimax | départ | 5 | 1 | ea27bb1c-9364-41ba-b612-2c2784475009 | is struck, drops the spear and falls backward to the left, ends lying flat and motionless on his back on the ground, the round shield lying on top of him | rejeté : lance coupée |
| levy_death | animate_image_pixminimax | départ | 5 | 2 | abdbb117-f9a4-4de9-aaa8-bd16f89ca380 | is struck and collapses backward to the left, ends lying flat and motionless on his back on the ground, spear and shield fallen beside him |  |
| archer_death | animate_image_pixminimax | départ | 5 | 2 | ced794a8-9dd3-4677-9eb7-af1e919a01c8 | is struck and collapses backward to the left, ends lying flat and motionless on the ground, the bow fallen beside |  |
| mask_death | animate_image_pixminimax | départ | 5 | 1 | ce705632-e1cd-4de4-b5aa-798a50a077e2 | is struck and collapses backward to the left, ends lying flat and motionless on the ground, blades fallen beside | rejeté : effet rouge |
| alchemist_death | animate_image_pixminimax | départ | 5 | 2 | 4e06bd70-be51-4c06-a364-e5ac791e0f9a | is struck and collapses backward to the left, ends lying flat and motionless on the ground, the pot broken and extinguished beside him |  |
| hound_death | animate_image_pixminimax | départ | 5 | 1 | e5a68627-610a-4c12-b6a9-106f146256be | is struck, legs give way and it collapses on its side, ends lying flat and motionless on the ground |  |
| brute_death | animate_image_pixminimax | départ | 5 | 1 | 7cc1c4e4-1968-423f-9465-9ac4ead5db4c | is struck, staggers, falls to his knees then collapses forward, ends lying flat and motionless on the ground, the blade fallen beside him |  |
| minotaur_death | animate_image_pixminimax | départ | 5 | 1 | b14b10d8-7403-4599-8271-0486c1bc3a6a | is struck, staggers, falls to his knees then collapses, ends lying flat and motionless on his side on the ground, the axe fallen beside him |  |
| elephant_death | animate_image_pixminimax | départ | 5 | 1 | 0d36584f-978c-4a3a-bb45-f705cf8e85b6 | is mortally struck, its legs give way, it sinks and rolls on its side, ends lying motionless on the ground, eyes closed, trunk limp | rejeté : pattes en l'air |
| cyclops_death | animate_image_pixminimax | départ | 5 | 1 | 4d285ee2-fd37-401c-b6ac-02d4e6ef604b | is mortally struck, staggers, falls to his knees then collapses, ends lying flat and motionless on his back on the ground, eye closed, the club fallen beside him | rejeté : éclats rouges |
| godking_death | animate_image_pixminimax | départ | 5 | 1 | 8bc95fa8-a452-4070-b0b2-4309a3f67de3 | is mortally struck, staggers, falls to his knees then collapses, ends lying flat and motionless on the ground, crown fallen, the sceptre fallen beside him | images 5, 6, 8 |
| king_attack2 | animate_image_pixminimax | départ | 9 | 1 | 430dc5d0-30dc-4cbb-88bd-f94572bba82a | lowers the spear to horizontal above the shield and thrusts it hard forward to the right in one powerful stab, then pulls it back and raises the spear vertical again; feet stay planted, the shield stays in front |  |
| king_death2 | animate_image_pixminimax | départ | 9 | 1 | c2fb91d8-4256-43ef-9169-11b4f93ebbb7 | is struck, lets go of the spear which falls behind his body, and falls backward to the left, ends lying flat and motionless on his back on the ground, the round shield lying on top of him |  |
| mask_attack2 | animate_image_pixminimax | départ | 9 | 1 | d5c8f5a3-a815-4d83-b01b-e4fecdad8254 | raises both curved blades, then slashes them down fast forward to the right, then returns to the ready stance; no light trails, feet stay planted |  |
| alchemist_attack2 | animate_image_pixminimax | départ | 9 | 1 | 3a1362be-f1b1-4f9b-ba7f-a2d704658b1e | holds the flaming pot in one hand, swings the arm back over his shoulder, then throws the pot overhand forward to the right like a ball, the pot flies out of the picture and he ends with empty hands stretched forward; his face keeps looking to the right, feet stay planted |  |
| hoplite_b_raw | edit_image_pixen | départ | 3 | 1 | 29d1bab9-57e9-4666-bfeb-5957f2a0a1e2 | only change the shield: the round shield face is painted deep crimson red with a thick polished bronze rim and a bold bronze chevron emblem in the middle; everything else stays identical |  |
| hoplite_c_raw | edit_image_pixen | départ | 3 | 1 | a775b93b-7e41-47b6-ab3f-5dc68d4da8ce | only change the helmet: it is a simple smooth conical polished bronze cap helmet without any crest, with a dark bearded face visible under it; everything else stays identical |  |
| hoplite_d_raw | edit_image_pixen | départ | 3 | 1 | f875465b-f52d-42a4-aa7d-be61eb93e66b | only change the helmet and shield: the red horsehair crest is longer and falls down his back like a tail, and the bronze shield has a dark bronze star emblem in the middle; everything else stays identical |  |
| cliff_raw | create_image_pixen | 528×152 | 4 | 2 | 5b76497a-89c9-4ddf-8890-7a25a266ca6b | wide horizontal rocky cliff wall at sunset, sheer burnt sepia and ochre stone face with vertical cracks and ledges, seen from a high front angle, dark brown shadows, lighter ochre rim at the foot where it meets dusty ground, no sky, no plants, even repeating rock pattern, muted earthy colours, game background strip |  |
| edge_raw | create_image_pixen | 528×80 | 4 | 2 | 9785df91-73e3-4eca-a740-11ec60bacc04 | wide horizontal strip seen from high above: along the top edge a broken ochre rocky cliff brink, below it a dark steel blue grey sea with small pale foam lines and black rocks, no sky, no horizon, no plants, muted colours, game background strip | rejeté |
| ground_raw | create_image_pixen | 160×160 | 4 | 1 | ba5ed749-99e9-4b1f-ae54-ea83f87efb25 | flat dusty earth ground texture seen from straight above, trampled ochre brown sand with a few tiny pebbles and faint cracks, very low contrast, even and uniform, no objects, no plants, no border, muted brown | rejeté |
| wall_a | create_image_pixen | 48×112 | 4 | 1 | 9ac31137-880e-4d72-9b0a-5e644fbca383 | tall narrow barricade heap running from top to bottom, piled fallen warriors bodies in dark indigo cloth stacked with round wicker and dark iron shields and broken spears, grim stylised, no blood, muted indigo, bone and brown colours, game prop |  |
| wall_b | create_image_pixen | 48×112 | 5 | 1 | 0622078b-0f7a-445a-80e4-200742864b4f | long vertical rampart made of stacked shields and fallen soldiers in indigo tunics, spears sticking out to the right, top to bottom column, muted indigo, pale bone and brown colours, no blood, game prop | rejeté |
| stakes_a | create_image_pixen | 60×112 | 4 | 1 | 7a3ef987-7073-42cb-9662-c966a782d759 | vertical row of sharpened wooden stakes palisade planted in the ground from top to bottom, all pointed tips leaning toward the right, brown wood, rope bindings, game prop | rejeté |
| stakes_b | create_image_pixen | 60×112 | 5 | 1 | d8282e73-ad40-487b-9809-dced578e0b6e | defensive line of six crossed sharpened wooden logs stacked in a vertical column, spikes pointing to the right, brown wood, game prop | rejeté |
| oil_a | create_image_pixen | 96×120 | 4 | 1 | 8ce6769f-d5a6-4ffc-8dc9-cbd3d9ec05e1 | flat puddle of black glossy oil on the ground seen from above, irregular tall oval shape, dark brown black with a few pale ochre reflections, completely flat, game prop |  |
| rock_a | create_image_pixen | 24×24 | 4 | 1 | 2e4ccc30-a3dc-429f-bc1f-a0d30920691f | single round rough grey brown boulder, simple bold shapes, game projectile |  |
| hoplite_b_walk | animate_image_pixminimax | départ | 5 | 2 | 200ccbad-b362-4e6f-883b-30da2bf90794 | marching forward in place, legs stepping in a steady looping walk cycle, the round shield stays held in front, the spear stays vertical, the cape sways a little, the head stays at the same height |  |
| hoplite_b_attack | animate_image_pixminimax | départ | 5 | 2 | 18e81685-206d-4e00-a866-ef47781ebf1b | lowers the spear to horizontal above the shield and thrusts it hard forward to the right in one fast stab, then pulls it back and raises the spear vertical again; feet stay planted, the shield stays in front |  |
| hoplite_b_death | animate_image_pixminimax | départ | 5 | 2 | 08417f95-67a7-4b0c-b95e-7fa4f70de8fd | is struck, drops the spear and falls backward to the left, ends lying flat and motionless on his back on the ground, the round shield lying on top of him |  |
| hoplite_c_walk | animate_image_pixminimax | départ | 5 | 2 | 2510c8eb-31d4-415a-aa64-35856109e08f | marching forward in place, legs stepping in a steady looping walk cycle, the round shield stays held in front, the spear stays vertical, the cape sways a little, the head stays at the same height |  |
| hoplite_c_attack | animate_image_pixminimax | départ | 5 | 2 | a825b964-8ce3-412c-9859-5ef1ccea5d6b | lowers the spear to horizontal above the shield and thrusts it hard forward to the right in one fast stab, then pulls it back and raises the spear vertical again; feet stay planted, the shield stays in front |  |
| hoplite_c_death | animate_image_pixminimax | départ | 5 | 2 | 36b97de7-f773-4341-826f-b4de2e17d196 | is struck, drops the spear and falls backward to the left, ends lying flat and motionless on his back on the ground, the round shield lying on top of him |  |
| hoplite_d_walk | animate_image_pixminimax | départ | 5 | 2 | 9ee4ea1e-4045-444b-88a8-27efa7e08779 | marching forward in place, legs stepping in a steady looping walk cycle, the round shield stays held in front, the spear stays vertical, the cape sways a little, the head stays at the same height |  |
| hoplite_d_attack | animate_image_pixminimax | départ | 5 | 2 | efad0993-30a6-40c5-8dc1-c43ab5d9191c | lowers the spear to horizontal above the shield and thrusts it hard forward to the right in one fast stab, then pulls it back and raises the spear vertical again; feet stay planted, the shield stays in front |  |
| hoplite_d_death | animate_image_pixminimax | départ | 5 | 2 | 26b9324f-c7a2-43b8-9c60-151f17aecc3b | is struck, drops the spear and falls backward to the left, ends lying flat and motionless on his back on the ground, the round shield lying on top of him |  |
| ground_b | create_image_pixen | 160×160 | 11 | 1 | 158ed8c4-195c-45e7-9231-5128d431d5ac | plain dry packed dirt floor seen from straight above, soft irregular blotches of slightly darker and lighter brown dust, a few tiny scattered pebbles, very low contrast, no lines, no stripes, no planks, no objects, no plants, seamless game terrain | rejeté |
| ground_c | create_image_pixen | 160×160 | 12 | 1 | c1c40d56-dd29-4bc2-aab9-2fa79440aa7c | plain dry packed dirt floor seen from straight above, soft irregular blotches of slightly darker and lighter brown dust, a few tiny scattered pebbles, very low contrast, no lines, no stripes, no planks, no objects, no plants, seamless game terrain | rejeté |
| stakes_c | create_image_pixen | 64×112 | 7 | 1 | 1c2e383a-6b50-4524-9e46-189857a35e7d | six long wooden stakes with sharpened tips planted in the ground one behind the other, each one leaning diagonally up to the right, vertical column from top to bottom, low mound of earth at their base, brown wood, game prop | rejeté |
| stakes_d | create_image_pixen | 64×112 | 8 | 1 | 0c4cd9dd-5eb7-4001-b85e-0ed97e95c6e0 | vertical row of big sharpened tree trunk stakes set in the earth, leaning up to the right against a charge, pale fresh cut wooden points, dark wood, game prop | rejeté |
| title_0 | create_image_pixen | 480×272 | 21 | 2 | 8d06b559-763a-4038-9941-5cce4f27402f | epic wide scene at blood orange dusk in ancient greece: seen from behind and slightly above, a dense phalanx of hoplites with crimson horsehair crests, crimson capes, round bronze shields and a forest of upright spears fills the lower left, facing right into a narrow rocky pass between a sheer dark cliff and the sea; far on the right an endless dark indigo horde with a silhouette of a giant and a war elephant in golden dust; dark smoky sky, empty calm sky area at the top, crimson only on the hoplites, ochre sepia and steel blue | rejeté |
| title_1 | create_image_pixen | 480×272 | 22 | 2 | 4794e306-b1aa-4595-899b-5329e11c402a | epic wide scene at blood orange dusk in ancient greece: seen from behind and slightly above, a dense phalanx of hoplites with crimson horsehair crests, crimson capes, round bronze shields and a forest of upright spears fills the lower left, facing right into a narrow rocky pass between a sheer dark cliff and the sea; far on the right an endless dark indigo horde with a silhouette of a giant and a war elephant in golden dust; dark smoky sky, empty calm sky area at the top, crimson only on the hoplites, ochre sepia and steel blue | rejeté |
| ground_d | create_image_pixflux | 160×160 | 3 | 1 | 618af553-3da2-47b4-96e8-9f7018483069 | dusty brown earth ground texture, bare dry trampled dirt, very subtle soft patches, a few tiny pebbles, flat, low contrast, muted sepia ochre brown, seamless tile, top down | rejeté |
| ground_e | create_image_pixflux | 160×160 | 4 | 1 | dd8ddb97-63e2-482d-903d-304ac88dd4c9 | dry sandy earth floor, muted brown dust with faint darker smudges and rare tiny stones, uniform flat low contrast pixel art terrain texture, top down | rejeté |
| title_2 | create_image_pixen | 480×272 | 31 | 2 | 84c17505-93d4-41f0-a7fc-3c3b1133ed00 | epic wide battle scene at blood orange dusk in ancient greece: on the left a dense phalanx of hoplites seen from behind, large in the foreground, crimson horsehair crests, crimson capes, round bronze shields and a forest of upright spears, facing right on a flat dusty coastal road; the same road is squeezed between a sheer dark cliff wall on the far side and the sea below; coming from the right along the road an endless dark indigo horde of spearmen with a huge horned giant and a war elephant looming in golden dust; dark smoky sky with calm empty area at the top, crimson only on the hoplites, ochre sepia and steel blue | rejeté |
| title_3 | create_image_pixen | 480×272 | 32 | 2 | bc8ac24e-a62c-47a4-a92e-85407cd1d956 | epic wide battle scene at blood orange dusk in ancient greece: on the left a dense phalanx of hoplites seen from behind, large in the foreground, crimson horsehair crests, crimson capes, round bronze shields and a forest of upright spears, facing right on a flat dusty coastal road; the same road is squeezed between a sheer dark cliff wall on the far side and the sea below; coming from the right along the road an endless dark indigo horde of spearmen with a huge horned giant and a war elephant looming in golden dust; dark smoky sky with calm empty area at the top, crimson only on the hoplites, ochre sepia and steel blue |  |
| ground_f | create_texture | 64 | — | 15 | d3f6f429-5eba-4cb9-880d-d10ff9f21342 | bare dry trampled earth ground with subtle darker dust patches, tiny pebbles and a few faint hairline cracks, very low contrast, calm |  |
| elephant_walk2 | animate_image_pixminimax | départ | 6 | 1 | a592a098-cf91-4537-8e12-e3dc6014bf09 | walking forward in place, heavy slow looping walk cycle, all four legs stepping, trunk swinging gently, the back stays at the same height |  |
| cyclops_walk2 | animate_image_pixminimax | départ | 6 | 1 | 00fa7ca0-ff52-4eb0-9d6d-2d80a63fbfdb | walking forward in place, heavy slow looping walk cycle, massive legs stepping, holding the tree trunk club, the head stays at the same height |  |
| minotaur_walk2 | animate_image_pixminimax | départ | 6 | 1 | 73fabc75-4fa3-4df2-aa66-1d0270741429 | charging forward in place, powerful looping run cycle, hooves stepping, head lowered with the horns pointing to the right, the axe held in both hands |  |
| brute_walk2 | animate_image_pixminimax | départ | 6 | 1 | 7eb7dcd2-071f-476c-9e5c-2433312d90f3 | walking forward in place, heavy slow looping walk cycle, big legs stepping, the huge blade held low, broken chains swinging, the head stays at the same height |  |
| godking_walk2 | animate_image_pixminimax | départ | 6 | 1 | af58579e-01ce-45e4-abe5-b48d14f39ce1 | walking forward in place with a slow majestic looping walk cycle, legs stepping under the skirt, the sceptre held upright, cape and gold chains swaying, the head stays at the same height |  |
| mask_death2 | animate_image_pixminimax | départ | 7 | 1 | f980761e-b141-4944-98e7-826626a98909 | grows weak, drops the blades and collapses backward to the left, ends lying flat and motionless on the ground; clean, no effects, no particles |  |
| cyclops_death2 | animate_image_pixminimax | départ | 7 | 1 | 57dabb62-6d3d-445b-a530-b4f044c0c52e | loses strength, closes his eye, drops the club, sinks to his knees then falls backward, ends lying flat and motionless on his back on the ground; clean, no effects, no particles, no impact marks |  |
| godking_death2 | animate_image_pixminimax | départ | 7 | 1 | c8e79a1b-983f-451d-8b12-a530953c2c93 | loses strength, head drops, sinks to his knees leaning on the sceptre then collapses on the ground, ends lying flat and motionless; clean, no effects, no particles, no impact marks | images 1, 2, 3, 5 |
| elephant_death2 | animate_image_pixminimax | départ | 7 | 1 | 2d72b607-5b29-4dc9-b4d0-ec2f13793026 | loses strength, front legs fold, then hind legs fold, it sinks down heavily on its belly with the legs tucked under the body, head and trunk drop to the ground, eyes closed, ends lying motionless; clean, no effects, no particles |  |
| cliff_b | create_image_pixen | 528×152 | 21 | 2 | 51d22c21-ce18-486b-beca-c7c59d36bc65 | massive natural rock face filling the whole picture, irregular angular boulders and craggy ledges, deep dark cracks, burnt sepia and dark umber stone, dim light catching a few upper left edges in ochre, fading to near black at the top, rubble and small fallen stones along the bottom, no sky, no ground plateau, no plants, no columns, game background strip | rejeté |
| cliff_c | create_image_pixen | 528×152 | 22 | 2 | f5a71936-1bc4-410a-b359-a063382f1735 | massive natural rock face filling the whole picture, irregular angular boulders and craggy ledges, deep dark cracks, burnt sepia and dark umber stone, dim light catching a few upper left edges in ochre, fading to near black at the top, rubble and small fallen stones along the bottom, no sky, no ground plateau, no plants, no columns, game background strip | rejeté |
| edge_b | create_image_pixen | 528×80 | 21 | 2 | 723ba217-22ea-4859-8f51-f2abc44b70c6 | horizontal strip seen from high above: a thin irregular eroded brink of brown earth and jagged rock along the top, a short dark shadowed drop below it, then dark steel blue sea waves with pale foam breaking against the rocks and a few golden sunset glints on the water, no cobblestones, no horizon, no sky, muted colours, game background strip | rejeté |
| edge_c | create_image_pixen | 528×80 | 22 | 2 | e7c85117-d8be-482a-846a-fffa255f6506 | horizontal strip seen from high above: a thin irregular eroded brink of brown earth and jagged rock along the top, a short dark shadowed drop below it, then dark steel blue sea waves with pale foam breaking against the rocks and a few golden sunset glints on the water, no cobblestones, no horizon, no sky, muted colours, game background strip |  |
| stake1 | create_image_pixen | 60×40 | 21 | 1 | ae6c7376-7b1c-4df2-86a8-53970ba373c0 | wooden spiked barricade element, two sharpened wooden stakes crossed and tied with rope, the long pale fresh cut points aimed up to the right, supported by a short log, brown wood, seen from high three quarter angle, game prop | rejeté |
| stake2 | create_image_pixen | 60×40 | 22 | 1 | dac757b0-718b-4205-8e53-d268f37cdb09 | three long sharpened wooden stakes side by side driven into a low mound of brown earth, all leaning strongly to the right, pale pointed tips at upper right, rope binding, game prop |  |
| stake3 | create_image_pixen | 56×48 | 23 | 1 | b07b3c75-c89e-402c-acfd-a14d71310c95 | wooden spiked barricade element, two sharpened wooden stakes crossed and tied with rope, the long pale fresh cut points aimed up to the right, supported by a short log, brown wood, seen from high three quarter angle, game prop | rejeté |
| oil_b | create_image_pixen | 96×120 | 21 | 1 | 68a29551-148d-4890-8226-4217df1f202c | flat spilled pool of glossy black oil on the ground seen from above, irregular tall oval shape, very dark indigo black with several curved pale blue grey shiny reflections on the surface, completely flat, game prop | reflets seulement |
| elephant_tower_a | edit_image_pixen | départ | 3 | 1 | dc08ecad-75f3-4952-b5b1-b2c4805456e7 | replace the empty wooden crate on the elephant's back with a solid war tower: dark brown wooden planks, crenellated battlements on top, indigo blue cloth hanging on its sides with a thin pale gold trim, three spears sticking up out of the top; the elephant stays identical | rejeté |
| tower_b | create_image_pixen | 36×48 | 3 | 1 | e1dd87cd-10de-4d13-884c-b2538968d12f | small square wooden war tower howdah for an elephant's back, seen from a corner at a high three quarter angle, solid dark brown plank walls, crenellated battlements on top, indigo blue cloth hanging on the sides with thin pale gold trim, three spears sticking up out of the top, chunky, simple bold shapes, game sprite | rejeté |
| tower_c | create_image_pixen | 36×44 | 8 | 1 | d2bc09d3-e900-49e3-8cc6-7189bfb41006 | solid square siege tower turret seen from a corner, dark brown wood, square merlons all around the top edge, indigo cloth drape with pale gold border on both visible faces, three upright spears inside, chunky, simple bold shapes, game sprite | étape vers tower_d |
| tower_d | edit_image_pixen | 36×36 | 4 | 1 | 255f0f08-b985-4cb0-8d5d-8a0a2065dd7d | shorter squat tower, darker brown wood, solid closed plank walls, two or three upright spears with wooden shafts sticking up out of the top, no metal knobs at the bottom, indigo cloth with thin pale gold trim stays on both faces | retenu, retouché par script |
| tower_e | edit_image_pixen | 36×40 | 4 | 1 | ba0ad6ff-347d-4b0e-a959-fb2aed5c1cda | only the wooden tower, remove the elephant and its cloth; squat dark brown wooden tower with battlements, indigo blue cloth banner with thin pale gold trim hanging on both visible faces, three spears sticking out of the top, flat bottom corner | rejeté |
| tower_f | create_image_pixen | 36×36 | 15 | 1 | 9290d88d-e5b7-451e-932a-6016ed02e49d | squat square wooden turret seen from a corner, closed dark brown plank walls, square merlons around the top edge, indigo cloth drape with pale gold border on both visible faces, three upright spears sticking out of the top, chunky, simple bold shapes, game sprite | rejeté |

Tour de l'éléphant : `war_tower()` et `tower()` de `tools/build_art.py` la recolorent, rehaussent ses lances et la posent sur chaque image à la place de la caisse d'origine.

## Icônes

`create_1_direction_object`, 32 px, `view=sidescroller`, 10 générations pour 64 images, id `b49a9a6e-f88e-4ef9-a695-a734e6cef599`.
Description commune : « ancient greek war game icon, single bold item centred, chunky readable silhouette, black outline, few colours ».
Cases 48 à 64 : images en plus, non demandées, gardées dans `raw/icons/x_*.png`. Extraites de la planche de revue, fond en damier retiré par couleur exacte.

- `spear` : bronze leaf-shaped spear head on a wooden shaft, diagonal
- `sword` : short leaf-bladed bronze greek sword, diagonal
- `club` : heavy knotted wooden club, diagonal
- `disc` : round bronze throwing discus with rings
- `bow` : golden recurve bow with an arrow nocked
- `ares_edge` : bronze sword blade with a bright gleaming sharp edge and red glow
- `athena_guard` : round bronze shield with a white owl emblem
- `hera_blood` : golden goblet overflowing with dark red liquid drop
- `heracles_arm` : strong flexed muscular bare arm with bronze bracer
- `hermes_step` : leather sandal with small white wings
- `asclepius` : wooden staff with one green snake coiled around it
- `quiver` : bundle of three javelins tied with a cord
- `merchant` : open hand holding a pile of bronze coins
- `fury` : screaming orange flame shaped like a face
- `gravedigger` : iron shovel stuck in a small mound of earth with a skull
- `relief` : two curved bronze arrows swapping places in a circle
- `thorns` : round bronze shield covered with sharp iron spikes
- `last_stand` : single corinthian bronze helmet with red crest, cracked
- `zeus_spear` : spear made of bright yellow lightning
- `vampire` : two-handled greek wine cup with purple grapes
- `carapace` : turtle shell made of bronze plates
- `critical` : single golden eye with a crescent moon above it
- `fire_javelins` : javelin with a burning orange flaming tip, diagonal
- `favor` : horn of plenty overflowing with golden fruits
- `masonry` : small stone altar with a skull on top
- `echo` : bronze war horn with sound waves
- `shield` : plain round polished bronze shield seen from the front
- `armor` : bronze muscle cuirass breastplate
- `javelin` : one slim javelin with an iron tip, diagonal
- `king` : golden crown with crimson cloth
- `wall` : heap of stacked round shields and skulls forming a wall
- `stakes` : three sharpened wooden stakes leaning side by side
- `oil` : black clay jar spilling glossy black oil
- `wine` : terracotta greek amphora full of red wine
- `rage` : clenched red glowing fist
- `aegis` : golden shield with a gorgon face glowing white
- `zeus` : jagged yellow lightning bolt
- `bundle` : bundle of many wooden arrows tied with a red ribbon
- `phalanx` : three overlapping round bronze shields in a row with three upright spears behind
- `assault` : two crossed bronze swords pointing up
- `tortoise` : roof of overlapping round bronze shields forming a dome
- `line` : crimson banner flag planted on a horizontal line
- `javelins` : three javelins flying in parallel, diagonal
- `warcry` : open shouting mouth of a warrior in bronze helmet with sound lines
- `bronze` : two stacked bronze ingots
- `wood` : pile of three brown cut logs
- `corpses` : grey bone skull with two crossed bones

## Interface, médaillons et armes du roi (37 générations)

Cadres, cartes, barres, podium, galons, couronne de tête et pièces des médaillons : **dessinés par `tools/build_ui.py`**, sans générateur.
Armes du roi : dessinées par `tools/build_art.py` (`weapon`, `bow`) sur le corps inchangé de `king_v2`, puis animées ci-dessous.
Retouches après coup : `retouch()` (traînées effacées, flèches redressées, projectile en vol retiré). Maquettes : `tools/mockup_ui.py`.

### Icônes, second lot

`create_1_direction_object`, 32 px, `view=sidescroller`, 10 générations pour 64 images, id `5a380438-dd17-4e59-8a01-4df08fa439a9`.
Même description commune que le premier lot ; `style_images` : shield, sword, zeus, athena_guard, fire_javelins, masonry, king, javelins.
Extraites de la planche de revue. Images non retenues : `raw/icons/y_*.png`. `shield_bash` (éclats) et `viewers` (points de la bulle) sont retouchées par script.

- `static` (image 0) : round bronze shield crackling with yellow electric sparks all around
- `finisher` (image 2) : two crossed bronze swords with one big bright white four-point star impact where they cross
- `power_haste` (image 4) : bronze hourglass with golden sand and a small yellow lightning bolt beside it
- `ignite` (image 6) : bronze spear head wrapped in orange flames pointing up
- `ballistics` (image 9) : javelin flying along a dotted curved arc trajectory toward a round target
- `wall_blast` (image 10) : stone wall made of blocks exploding apart with orange blast in the middle
- `martyr` (image 12) : broken bronze spartan helmet lying with a glowing golden soul flame rising from it
- `wall_dps` (image 15) : low wall of stacked round bronze shields with iron spear points sticking out
- `last_breath` (image 16) : pale blue ghost soul in the shape of a spartan helmet, wispy tail
- `tyche` (image 18) : bronze wheel of fortune with eight spokes and a green four-leaf clover at the centre
- `interest` (image 21) : stack of golden coins with a green sprout growing from the top
- `shield_regen` (image 23) : round bronze shield half broken, being repaired by a smith hammer
- `lifesteal` (image 57) : bronze dagger with red blood drops and a red heart
- `assault_damage` (image 27) : three bronze spear heads charging side by side pointing right, with speed lines
- `shield_bash` (image 28) : big round bronze shield thrust forward to the right with white impact lines
- `spear_throw` (image 62) : one long golden spear flying to the right with a bright light trail
- `leap` (image 32) : bronze greave and sandal leg stomping down with circular shock wave rings on the ground
- `royal_guard` (image 34) : golden crown above two crossed bronze spears and a small shield
- `whirlwind` (image 36) : bronze sword surrounded by a circular pale wind swirl
- `banner` (image 38) : tall crimson war banner hanging from a golden crossbar pole planted in the ground
- `heavy` (image 40) : big bronze clenched gauntlet fist surrounded by rising golden energy chevrons
- `riposte` (image 43) : round bronze shield with a sword counter striking out from behind it and a white spark
- `banish` (image 44) : clay greek tablet broken in half by a big red cross
- `reroll` (image 46) : two bone knuckle dice with black dots
- `viewers` (image 48) : ancient greek theatre mask with a small speech bubble above it
- `veteran` (image 50) : bronze military medal shield with two golden chevrons
- `laurel` (image 52) : golden green laurel wreath crown, open at the top, round

### Emblèmes des dieux

`create_1_direction_object`, 44 px, `view=sidescroller`, 10 générations pour 16 images, id `d9367b6a-cb76-4809-89b1-06a6101282c3`, palette
`#050404 #3a2410 #683d1a #8a5f28 #b98a3e #e6c27a #f6d47d #fff4cf`. Description commune : « emblem struck in gold relief for an ancient greek coin, single bold
symbol centred, front view, chunky readable silhouette, black outline, flat transparent background, no coin, no circle, no frame ».
Non retenus : `raw/emblems/x_*.png`.

- `ares` (image 0) : fierce bronze greek war helmet with crest in front view, angry
- `athena` (image 2) : wise owl with big round eyes, front view, wings folded
- `zeus` (image 5) : thick thunderbolt with pointed prongs at both ends, diagonal, ancient greek style
- `hephaestus` (image 7) : heavy blacksmith hammer over an anvil
- `hades` (image 8) : two-pronged bident spear behind a human skull
- `hermes` (image 15) : winged herald staff with two coiled snakes

### Animations du roi armé

`animate_image_pixminimax`, 8 images, `view=high top-down`, `direction=east`, départ `raw/king_<arme>_start.png` (116×76), 1 génération chacune.
Marches : dernière image imposée = première. `king_heavy` (la lance) part de `king_spear_start.png`.

| Fichier brut | Graine | Identifiant | Prompt |
|---|---|---|---|
| king_disc_attack | 3 | f096079a-a5f1-4751-b674-cfbca046238a | swings the arm with the bronze disc back behind his shoulder, then hurls it forward to the right with the arm fully stretched, the disc flies out of the picture to the right, his hand is empty, then he raises his arm back; feet stay planted, shield stays in front |
| king_bow_attack | 3 | d9feba4f-bfef-4f4d-9c56-0b430e63f6c6 | pulls the string of the golden bow far back with an arrow nocked pointing right, aims, then releases, the arrow flies out to the right, the bow stays vertical in front of him; feet stay planted |
| king_club_heavy | 3 | 645d1713-e165-4ea5-8325-5edb206f7c75 | jumps up with the club raised in both hands high above his head, then crashes down slamming the club onto the ground in front with huge force, crouched low, then stands back up to the first pose |
| king_sword_attack | 3 | 3d794788-c58f-4ea6-ad04-1c2f0137df19 | lunges slightly and slashes the sword hard forward to the right in one fast diagonal cut from high to low, the blade sweeps in front of the shield and stretches out to the right, then he raises the sword back to the first pose; feet stay planted, shield stays in front |
| king_sword_heavy | 3 | 2035e5a9-13b6-4a10-b05c-35b6f7163302 | crouches, then spins around once full circle with the sword stretched out horizontally at arm's length, crimson cape flying around him, then returns to the first pose facing right |
| king_disc_heavy | 3 | 501c66f5-596d-4c6f-bdd0-50e1ebffb5ff | twists his whole body backward winding up with the disc low behind him, then unwinds violently and hurls the disc forward to the right with his arm stretched, cape flying, then returns to the first pose |
| king_bow_heavy | 3 | cf55d07c-6ca0-44a0-a98f-b9986844d6d4 | leans back, points the golden bow upward to the right at an angle, pulls the string very far back with several arrows nocked in a fan, holds, then releases them all at once, then returns to the first pose |
| king_club_attack | 3 | a6123fa5-1b3d-433d-af2f-9ed43a6be66f | raises the heavy club high above his head then smashes it down hard to the right in front of him onto the ground, body leaning into the blow, then lifts the club back to the first pose; feet stay planted, shield stays in front |
| king_heavy | 3 | 9da81252-a201-4bf4-8eb8-4e192d6ef09d | crouches low pulling the spear far back horizontally, then lunges deeply forward to the right with a huge long step, the spear fully stretched out horizontally, cape flying behind, then returns to the first pose |
| king_sword_death | 1 | fcba09e7-9434-4899-802d-a3d07484024b | is struck, lets go of the sword which falls on the ground beside him, and falls backward to the left, ends lying flat and motionless on his back on the ground, the round shield lying on top of him; clean, no blood, no effects |
| king_club_death | 1 | 2e74d57a-1f4b-4004-9e17-d48a15188e79 | is struck, lets go of the club which falls on the ground beside him, and falls backward to the left, ends lying flat and motionless on his back on the ground, the round shield lying on top of him; clean, no blood, no effects |
| king_club_walk | 5 | 6e8da50b-4dd9-40bb-859a-a59e6c389116 | marching forward in place with a proud steady looping walk cycle, legs stepping, the round shield stays held in front, the club is held still in the same position beside the shield, the long cape sways, the head stays at the same height |
| king_bow_walk | 5 | 6366763e-e5cc-4543-897d-c2d6dd1de79a | marching forward in place with a proud steady looping walk cycle, legs stepping, the round shield stays held in front, the bow is held still in the same position beside the shield, the long cape sways, the head stays at the same height |
| king_disc_walk | 5 | e384f76c-a3d9-45b2-9a78-6a65305fdfdd | marching forward in place with a proud steady looping walk cycle, legs stepping, the round shield stays held in front, the disc is held still in the same position beside the shield, the long cape sways, the head stays at the same height |
| king_bow_death | 1 | 469e92f8-53c7-4dd6-ab33-4668c24ee0c6 | is struck, lets go of the bow which falls on the ground beside him, and falls backward to the left, ends lying flat and motionless on his back on the ground, the round shield lying on top of him; clean, no blood, no effects |
| king_sword_walk | 5 | a9272482-1176-40ce-851f-70aebee10c57 | marching forward in place with a proud steady looping walk cycle, legs stepping, the round shield stays held in front, the sword is held still in the same position beside the shield, the long cape sways, the head stays at the same height |
| king_disc_death | 1 | 791b6eb4-2ad9-4a81-a890-4050efed5b69 | is struck, lets go of the disc which falls on the ground beside him, and falls backward to the left, ends lying flat and motionless on his back on the ground, the round shield lying on top of him; clean, no blood, no effects |

## Musique

`create_music` (10 générations, deux prises) puis `make_music_loop` (4). Retenu : prise 1. Fichier = intro puis boucle, sans outro ; points de boucle dans `out/music/music.json`. Volume ajusté, Ogg Vorbis q4.
Exclusions : « choir, electric guitar, synthesizer, fade out ».

| Fichier | Tempo | Morceau | Boucle retenue | Autre prise | Style |
|---|---|---|---|---|---|
| camp.ogg | 72 | d3ede454-b00c-4768-bec4-6d798f6d9c89 | 9a54f926-c702-46a0-a8dd-9b9396327f51 | de50af82-ecbc-4574-8a33-5240cdf7be3c | Calm night camp before battle in ancient Greece: a solo plucked lyre plays a sparse melancholic modal melody, a soft wooden aulos flute answers now and then, one low frame drum beats slowly far away, warm quiet drone underneath, intimate and grave mood, steady level throughout, ending on a held lyre note. |
| battle.ogg | 120 | 2d01bae9-1d0a-4990-add2-e292740e4a78 | e13ea419-29bb-47a2-b026-4c5740c815a4 | 68db3932-8d61-47ef-af4f-a8ed9a2110bf | Ancient Greek battle music for a video game: big war drums and hand frame drums drive a steady marching rhythm, clashing bronze shields and stomps mark the accents, a rough reed aulos plays a short tense modal riff, low lyre strings pulse underneath, determined heroic and dusty mood, constant energy throughout, ending on one drum hit. |
| boss.ogg | 96 | 7e08f5d6-d008-4913-9114-fde2f34920da | 9d1f9d3b-9c30-497d-b043-845a5b7e3c14 | c1824d66-4820-4d21-906d-87fe808a868a | Heavy boss fight music with ancient Greek instruments: huge slow thundering war drums and deep bass drums, a low bronze war horn blasts menacing two note calls, dissonant bowed lyre strings scrape in tension, metal chains and anvil hits on the off beats, crushing mythic dread, relentless energy throughout, ending on one giant drum strike. |
