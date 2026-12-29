extends RefCounted
## Oiled timber on top of the steel balusters. Both the visible cylinder
## and the contact envelope use this finite centreline and diameter.
const S=preload("res://hold/defense.gd")
const AXES=[-.119,1.63]
const DIAMETER=.073
static func bottom(x):return Vector3(x,.92,S.LOWER)
static func top(x):return Vector3(x,S.H+.92,S.UPPER)
static func closest(p,x):return Geometry3D.get_closest_point_to_segment(p,bottom(x),top(x))
