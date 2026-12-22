"""Power clips read from integration/src/shared/PowerFlipbooks.luau.
Timings use zero-based impact frames. The game's post-film tail is excluded.
"""
FRAMES=(48,84,144)
CONTACT=(19,34,82)
HOLD=(3,4,5)
TITLES={'cheetah': ('Sky Pounce', 'Wind Blades', 'Gale Rush'),
 'cheetah_dino': ('Sky Pounce', 'Wind Blades', 'Gale Rush'),
 'cheetah_hurricane': ('Twister Tail', 'Eye of the Storm', 'Landfall'),
 'cheetah_lightning': ('Zigzag Bolt', 'Chain Lightning', 'Lightspeed'),
 'cheetah_thunder': ('Thunder Rake', 'Thunderhead', 'Stormbreak'),
 'elephant': ('Tusk Sweep', 'Titan Orb', 'Fault Line'),
 'elephant_dino': ('Tusk Sweep', 'Fossil Spikes', 'Fault Line'),
 'elephant_frost': ('Tusk Sweep', 'Glacial Surge', 'Fault Line'),
 'elephant_war': ('Tusk Sweep', 'War Cry', 'Fault Line'),
 'flamingo': ('Stilt Kick', 'Feather Darts', 'Flamboyance'),
 'flamingo_dino': ('Stilt Kick', 'Feather Darts', 'Flamboyance'),
 'flamingo_frost': ('Frost Crescent', 'Frozen Pyre', 'Absolute Zero'),
 'flamingo_peacock': ('Crown Strike', 'Royal Fan', 'Coronation'),
 'flamingo_phoenix': ('Flame Quills', 'Firebird', 'Rebirth'),
 'flamingo_thunderbird': ('Thunder Call', 'Storm Stomp', 'Skybreaker'),
 'giraffe': ('Sky Kick', 'Sky Lance', 'Rain of Lances'),
 'giraffe_acacia': ('Thorn Lash', 'Thorn Grove', 'Great Acacia'),
 'giraffe_amber': ('Amber Hammer', 'Amber Burst', 'Amber Scythe'),
 'giraffe_diamond': ('Diamond Lash', 'Diamond Prison', 'Brilliant Cut'),
 'giraffe_dino': ('Sky Kick', 'Sky Lance', 'Rain of Lances'),
 'jackal': ('Snap Bite', 'Spirit Pack', 'Pack Ambush'),
 'jackal_dino': ('Snap Bite', 'Carrion Pounce', 'Pack Ambush'),
 'jackal_odin': ('Gungnir', 'Ravens', 'Ragnarok'),
 'jackal_pharaoh': ('Tomb Fang', 'Judgement of Anubis', "Pharaoh's Hunt"),
 'jackal_zeus': ('Storm Fang', 'Thunderbolt', 'Wrath of Olympus'),
 'lion': ('Claw Rush', 'Golden Roar', 'Royal Maul'),
 'lion_dino': ('Claw Rush', 'Dino Roar', 'Royal Maul'),
 'lion_moon': ('Crescent Claw', 'Moonfall', 'Lunar Eclipse'),
 'lion_shadow': ('Night Fang', 'Shadow Claws', 'Pride of Shadows'),
 'lion_sun': ('Solar Pounce', 'Solar Flare', 'Sunfall'),
 'meerkat': ('Quick Claw', 'Sun Orb', 'Burrow Blitz'),
 'meerkat_blackhole': ('Dark Star', 'Singularity', 'Event Horizon'),
 'meerkat_dino': ('Quick Claw', 'Frill Flare', 'Burrow Blitz'),
 'meerkat_star': ('Comet Dash', 'Comet Strike', 'Shooting Star'),
 'meerkat_storm': ('Ray Blast', 'Abduction Beam', 'Mothership'),
 'rhino': ('Shoulder Charge', 'Horn Lance', 'Stampede'),
 'rhino_crystal': ('Crystal Spires', 'Prism Beam', 'Shatterhorn'),
 'rhino_dino': ('Shoulder Charge', 'Club Quake', 'Stampede'),
 'rhino_earth': ('Upheaval', 'Fault Line', 'Earthsplitter'),
 'rhino_lava': ('Cinder Gore', 'Magma Eruption', 'Caldera Crash'),
 'tortoise': ('Spin Dash', 'Shell Nova', 'Jade Cannonball'),
 'tortoise_dino': ('Spin Dash', 'Plate Nova', 'Jade Cannonball'),
 'tortoise_island': ('Reef Ram', 'Island Surge', 'Tidal Breaker'),
 'tortoise_mesa': ('Boulder Roll', 'Rising Butte', 'Landslide'),
 'tortoise_woodland': ('Acorn Volley', 'Sprouting Grove', 'Great Oak')}
# Local studies for archived/unbooked meshes. These are not card definitions.
STUDIES={
 'elephant_sahara':('Ivory Gale','Sirocco','Dune Quake'),
 'elephant_ocean':('Breaker Tusk','Tidal Breath','Maelstrom'),
 'jackal_ocean':('Riptide Bite','Sea Howl','Abyssal Hunt'),
 'jackal_sphinx':('Riddle Fang','Sand Veil','Guardian Pounce'),
 'lion_ocean':('Reef Claw','Ocean Roar','King Tide'),
 'lion_sahara':('Dune Claw','Mirage Roar','Sandstorm'),
 'rhino_ocean':('Reef Charge','Tidal Horn','Tsunami'),
 'rhino_sahara':('Dune Charge','Sand Lance','Dune Breaker'),
 'tortoise_gemshell':('Gem Ram','Geode Flare','Facet Crash'),
 'tortoise_sahara':('Sand Dash','Dune Wall','Sandfall'),
}
def get(k):
    titles=TITLES[k] if k in TITLES else STUDIES[k]
    return [dict(title=t,hit=i/24,duration=n/24) for t,i,n in zip(titles,CONTACT,FRAMES)]
