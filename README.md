# Abyssal Lens (Bathysphere Ocean Explorer)

An iOS ocean-exploration photography game built with **SwiftUI** and **SpriteKit**:
- Pilot your **bathysphere** with the left thumbstick and snap photos with the shutter button.
- **Oxygen** drains while submerged (faster in deeper water); surface or dock to refill and upgrade.
- **Depth & Rarity**: Going deeper darkens the ocean and unlocks rarer species with higher base payouts (from *Sunlit Chromis* in shallow water up to *Hadal Crown Leviathan* in deep trenches).

## Building an `.ipa` with GitHub Actions
1. Push this folder's contents to a GitHub repository.
2. Go to the **Actions** tab and run **Build Unsigned iOS IPA** (or push to `main`).
3. Download the `AbyssalLens-ipa` artifact containing `AbyssalLens-unsigned.ipa`.
4. Import `AbyssalLens-unsigned.ipa` into **LiveContainer** on your iOS device to launch and test it.
