(function() {
	const hud = document.getElementById('hud');
	const speedEl = document.getElementById('speed');
	const gearEl = document.getElementById('gear');
	const unitEl = document.getElementById('unit');
	const seatbeltEl = document.getElementById('seatbelt');
	const seatbeltOnAudio = document.getElementById('seatbelt-on');
	const seatbeltOffAudio = document.getElementById('seatbelt-off');
	const seatbeltBar = document.getElementById('seatbelt-bar');
	const fuelBar = document.getElementById('fuel-bar');
	const fuelText = document.getElementById('fuel-text');
	const healthBar = document.getElementById('health-bar');
	const rpmBar = document.getElementById('rpm-bar');

	function clamp(num, min, max) { return Math.min(Math.max(num, min), max); }

	function setDisplay(show) {
		if (show) hud.classList.remove('hidden');
		else hud.classList.add('hidden');
	}

	function setSeatbelt(on, playSound, volume) {
		if (seatbeltBar) {
			const color = on ? '#22c55e' : '#ef4444';
			seatbeltBar.style.background = color;
			seatbeltBar.style.boxShadow = `0 0 10px ${color}cc`;
		}
		if (playSound) {
			try {
				const audio = on ? seatbeltOnAudio : seatbeltOffAudio;
				if (audio) {
					audio.volume = typeof volume === 'number' ? Math.max(0, Math.min(1, volume)) : 0.6;
					audio.currentTime = 0;
					audio.play();
				}
			} catch (e) {}
		}
	}

	function update(data) {
		if (typeof data.display === 'boolean') setDisplay(data.display);
		if (typeof data.unit === 'string') unitEl.textContent = data.unit.toUpperCase();
		if (typeof data.speed === 'number') speedEl.textContent = Math.round(data.speed);
		if (typeof data.gear === 'string' || typeof data.gear === 'number') gearEl.textContent = String(data.gear).toUpperCase();
		if (typeof data.seatbelt === 'boolean') setSeatbelt(data.seatbelt, data.seatbeltSound, data.volume);
		if (typeof data.rpm === 'number') {
			const r = clamp(data.rpm * 100, 0, 100);
			rpmBar.style.width = r + '%';
			// RPM: inverse color (green low, red high)
			const rpmColor = r < 60 ? '#22c55e' : r < 85 ? '#eab308' : '#ef4444';
			rpmBar.style.background = rpmColor;
			rpmBar.style.boxShadow = `0 0 20px ${rpmColor}cc`;
		}
		if (typeof data.fuel === 'number') {
			const f = clamp(data.fuel, 0, 100);
			fuelBar.style.width = f + '%';
			// Fuel: red low -> green high
			const fuelColor = f > 60 ? '#22c55e' : f > 30 ? '#eab308' : '#ef4444';
			fuelBar.style.background = fuelColor;
			fuelBar.style.boxShadow = `0 0 20px ${fuelColor}cc`;
		}
		if (typeof data.health === 'number') {
			const h = clamp(data.health, 0, 100);
			healthBar.style.width = h + '%';
			// Health: red low -> green high
			const hpColor = h > 60 ? '#22c55e' : h > 30 ? '#eab308' : '#ef4444';
			healthBar.style.background = hpColor;
			healthBar.style.boxShadow = `0 0 20px ${hpColor}cc`;
		}
	}

	window.updateHud = update;
})();


