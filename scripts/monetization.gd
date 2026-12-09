extends Node
## PLACEHOLDER monetization hooks, registered as the "Monetization" autoload.
##
## Nothing here talks to a real ad network or the App Store yet. The HUD shows a
## simulated ad when `show_rewarded_ad` is called, and purchases always fail with
## a friendly message. To ship real monetization:
##   * Rewarded ads: install an iOS ads plugin (for example an AdMob plugin for
##     Godot 4) and call its rewarded-video API inside `show_rewarded_ad`,
##     invoking `on_reward` from the plugin's "user earned reward" callback.
##   * In-app purchases: install a StoreKit plugin for Godot 4, register the
##     product ids below in App Store Connect, and grant gems in `purchase`
##     once the transaction is verified.

signal ad_requested(placement: String, on_reward: Callable)
signal purchase_finished(product_id: String, success: bool)

const PRODUCTS := [
	{"id": "gems_pouch", "name": "Pouch of Gems", "gems": 100, "price": "$0.99"},
	{"id": "gems_crate", "name": "Crate of Gems", "gems": 600, "price": "$4.99"},
	{"id": "gems_barn", "name": "Barn of Gems", "gems": 1500, "price": "$9.99"},
	{"id": "remove_ads", "name": "Remove Ads", "gems": 0, "price": "$2.99"},
]


func show_rewarded_ad(placement: String, on_reward: Callable) -> void:
	# PLACEHOLDER: the HUD listens for this and plays a simulated ad.
	ad_requested.emit(placement, on_reward)


func purchase(product_id: String) -> void:
	# PLACEHOLDER: no store is connected, so every purchase is declined.
	Game.toast.emit("The store isn't connected yet. This button is a placeholder.")
	purchase_finished.emit(product_id, false)
