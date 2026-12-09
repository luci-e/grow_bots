extends FieldLayer
## Base for formula layers that cover the whole world and are computed, not
## stored. They attach themselves when created and ignore add/take requests.

const WORLD := AABB(Vector3(-1e6, -1e6, -1e6), Vector3(2e6, 2e6, 2e6))


func on_created(ctx: SimContext) -> void:
	super(ctx)
	bounds = WORLD
	var problem := ctx.fields.add_layer(ctx, self)
	if not problem.is_empty():
		ctx.errors.append(problem)
