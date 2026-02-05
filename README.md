# 🚗 Botz Speedometer

> ⚠️ **NOTICE: This project is no longer maintained**

[![Demo Video](https://img.shields.io/badge/YouTube-Demo-red?style=for-the-badge&logo=youtube)](https://youtu.be/G2p_E3XnEqE)

A DUI-based 3D speedometer HUD for FiveM servers, featuring a sleek design that attaches near the player's vehicle.

---

## ❌ Why This Project Was Discontinued

This speedometer was built as an experimental/learning project using **DUI (Direct User Interface)** technology. While it looks great, it comes with **significant performance drawbacks**:

### High Resource Usage Reasons:

1. **Frame-by-Frame Rendering (`Wait(0)`)** - The main loop runs every single frame when active, meaning all calculations execute 60+ times per second continuously.

2. **DUI/Browser Overhead** - DUI uses an embedded Chromium browser to render the HTML/CSS/JS interface. This is inherently more resource-intensive than native GTA V drawing methods.

3. **Intensive Per-Frame Calculations:**
   - World coordinate transformations
   - 3D to 2D screen projections (`World3dToScreen2d`)
   - Distance-based dynamic scaling
   - Entity coordinate and heading lookups
   - Sprite drawing operations

4. **Seatbelt Crash Detection** - Additional physics calculations (speed deceleration tracking) running every frame.

5. **Multiple Native Calls** - Heavy use of native functions like `GetEntityCoords`, `GetEntityHeading`, `GetGameplayCamCoord`, `DrawSprite`, etc., all called every frame.

### Performance Impact
On lower-end systems or servers with many players, this can cause noticeable FPS drops and increased client-side resource usage (0.15ms+ idle).

---

## 🔧 Features (For Reference)

- 3D HUD that follows the player in-vehicle
- Real-time speed, gear, RPM, fuel, and health display
- MPH/KPH toggle
- Seatbelt system with crash/eject mechanics
- Configurable positioning and scaling
- ox_lib integration for settings dialog
- community_bridge support for fuel systems

---

## 📦 Dependencies

- [ox_lib](https://github.com/overextended/ox_lib)
- [community_bridge](https://github.com/community-bridge/community_bridge)

---

## 🚀 Use This As A Stepping Stone

**You are free to use this project as a base for your own speedometer!** 

Here are some suggestions to improve performance:

- Replace `Wait(0)` with `Wait(50)` or higher for less frequent updates
- Consider using native drawing instead of DUI for better performance
- Throttle the crash detection calculations
- Cache values that don't change every frame
- Use NUI focus events to pause updates when not needed

---

## 📜 License & Credits

**If you use this project or any part of it, please provide credit:**

```
Original Author: Botz
GitHub: [Your GitHub Link Here]
```

Feel free to fork, modify, and improve upon this work. Just remember to give credit where it's due! 🙏

---

## 📹 Preview

[![Watch the Demo](https://img.youtube.com/vi/G2p_E3XnEqE/maxresdefault.jpg)](https://youtu.be/G2p_E3XnEqE)

---

*This project was a fun experiment in DUI-based HUDs. While not optimized for production use, it serves as a good learning resource for FiveM developers interested in 3D HUD systems.*
