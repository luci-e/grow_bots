extends "global_formula.gd"
## Base for the world-wide layers a planet_surface owns. `surface()` is the
## owner, which knows the planet's settings and its time of day.

const PlanetSurface := preload("../objects/planet_surface.gd")


func surface(ctx: SimContext) -> PlanetSurface:
	return ctx.world.get_object(owner_id)
