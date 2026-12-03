class_name ItemContext
extends RefCounted
## Everything an item effect needs: the combat world and the chosen target.

var world : ECSWorld
var grid : RiverGrid
var energy : EnergyEconomy
var units : UnitPlacementService
## World node, parent of spawned visuals (mud tiles, rafts).
var parent : Node
## Where the card was dropped (world space) and that cell.
var position : Vector2
var cell : Vector2i
## The chosen trash or jukung (-1 for tile and player targets).
var target_id : int = -1
