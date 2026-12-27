# frozen_string_literal: true

# Compare the 16 x 16 crops relative to the amount of non-white content.
# Weight colour changes separately so a similar outline cannot hide a new label.
class Catalog::PhotoDistance
  def self.between(first, second)
    difference = colour = energy = 0
    2.step(769, 3) do |index|
      red = first.getbyte(index) - second.getbyte(index)
      green = first.getbyte(index + 1) - second.getbyte(index + 1)
      blue = first.getbyte(index + 2) - second.getbyte(index + 2)
      difference += red**2 + green**2 + blue**2
      colour += (red - green)**2 + (green - blue)**2 + (blue - red)**2
      3.times do |offset|
        energy += (255 - first.getbyte(index + offset))**2 + (255 - second.getbyte(index + offset))**2
      end
    end

    shape = Math.log(ratio(first) / ratio(second)).abs
    Math.sqrt(difference.fdiv(energy)) + 0.2 * Math.sqrt(colour.fdiv(energy)) + 0.19 * [ shape, 0.6 ].min
  end

  def self.ratio(bytes)
    bytes.getbyte(0).fdiv(bytes.getbyte(1))
  end
end
