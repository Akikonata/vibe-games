#!/usr/bin/env python3
"""Prepare Tripo3D prompts and orchestrate batch asset generation safely."""
from pathlib import Path

PROMPTS = {
    "tower_base": (
        "Cute stylized 3D game prop, circular maple wood turntable pedestal base for a toy block tower, "
        "smooth warm blond oak wood grain, rounded chamfered rim inlaid with brushed brass scale markings "
        "and pastel macaron colored bead accents around the bottom edge, matte-satin lacquer toy finish, "
        "symmetrical flat top platform, isolated centered single object, no text"
    ),
    "tower_crown": (
        "Cute stylized 3D game prop, whimsical pastel macaron toy castle crown finial with a small pastel "
        "mint and peach wooden pinwheel and golden star orb on top, smooth rounded maple wood and glossy "
        "lacquer paint, Pixar toy miniature aesthetic, centered symmetrical silhouette, no text"
    ),
    "mascot_bear": (
        "Cute stylized 3D game character toy figurine, chubby miniature wooden craft bear artisan wearing "
        "a pastel mint apron and tiny peach beret hat, cheerful friendly smiling face, holding a tiny "
        "wooden block, smooth maple wood and pastel satin painted toy finish, standing upright pose on "
        "both feet, Pixar collectible toy aesthetic, isolated single object, no text"
    ),
    "obstacle_crate": (
        "Cute stylized 3D puzzle game block, compact cube-shaped maple wooden toy crate reinforced with "
        "rounded corner planks and tied neatly with a glossy pastel peach pink ribbon bow on top, "
        "smooth beveled edges, warm toy workshop PBR finish, solid closed cube proportions, no text"
    ),
    "obstacle_starpod": (
        "Cute stylized 3D puzzle game collectible block, plump rounded square pastel sky-blue translucent "
        "candy capsule frame holding a glowing chubby golden five-pointed star inside, smooth glossy toy "
        "resin and maple wood corner studs, compact cube silhouette, no text"
    ),
    "obstacle_stone": (
        "Cute stylized 3D puzzle game obstacle block, chunky rounded lavender-gray matte ceramic toy stone "
        "cube embedded with cute polished brass wind-up gears and rivets on its faces, stylized chunky "
        "bevels, clean compact cube silhouette, no text"
    ),
    "prop_mallet": (
        "Cute stylized 3D game booster prop, chunky wooden toy carpenter mallet hammer with a smooth maple "
        "handle and oversized pastel peach-pink cushioned barrel head with mint and gold decorative bands, "
        "glossy lacquer toy finish, clean upright silhouette, no text"
    ),
    "prop_bomb": (
        "Cute stylized 3D game booster prop, chubby round pastel coral-pink candy toy bomb with a white "
        "frosting swirl band, brushed gold collar, and a short braided fuse topped with a bright yellow "
        "star spark, glossy enamel toy finish, centered object, no text"
    ),
    "treasure_chest": (
        "Cute stylized 3D game reward prop, plump pastel butter-yellow and maple wood miniature treasure "
        "chest with glossy peach trim, brass heart clasp, slightly ajar lid overflowing with colorful "
        "pastel star candies and gold coins, Pixar toy render style, centered object, no text"
    ),
}

out_dir = Path("/Users/panzheng/Documents/vibe-games/tmp/cylinder-blocks/tripo")
out_dir.mkdir(parents=True, exist_ok=True)
for name, text in PROMPTS.items():
    (out_dir / f"{name}.prompt.txt").write_text(text + "\n", encoding="utf-8")
print(f"Wrote {len(PROMPTS)} Tripo3D prompt files to {out_dir}")
