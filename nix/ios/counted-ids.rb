# Loaded by the Podfile. CocoaPods and some podspecs draw each new Xcode object's ID
# from SecureRandom.hex(12); counting instead makes the project come out the
# same each time. IDs from JavaScript start with AA, these with BB.
require 'securerandom'

module CountedIds
  def hex(length = nil)
    return super unless length == 12

    @xcode_objects = (@xcode_objects || 0) + 1
    format('bb%022x', @xcode_objects)
  end
end
SecureRandom.singleton_class.prepend(CountedIds)
