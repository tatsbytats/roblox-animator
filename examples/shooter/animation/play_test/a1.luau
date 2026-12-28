for _, kind in { "M4A1", "BarrettM82" } do
	take(kind) task.wait(1.0)
	for _, phi in { 0, -20, -45, -58, -65, -75, 30, 60 } do
		settle(phi) prone(true) task.wait(0.8)
		local w = watch(0.8)
		tell(("%s wall at %d"):format(kind, phi), w)
		out[#out] ..= (" | barrel %.0f, chest %.0f"):format(barrel(), chestYaw())
	end
	prone(false)
end
return done()
