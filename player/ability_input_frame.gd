class_name AbilityInputFrame
extends RefCounted
## Per-tick Ballistic-only edges, sampled beside (not inside) the frozen
## InputFrame contract. DS4: L1/R1 abilities, D-pad Up/Down + Triangle buy,
## Circle swaps ability slots. Keyboard: Q/E, Up/Down arrows, F buy, G swap.

var ability_1_pressed: bool = false
var ability_2_pressed: bool = false
var shop_up: bool = false
var shop_down: bool = false
var shop_buy: bool = false
var shop_swap: bool = false


func any() -> bool:
	return ability_1_pressed or ability_2_pressed or shop_up or shop_down or shop_buy or shop_swap
