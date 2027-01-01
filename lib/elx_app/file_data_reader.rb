# frozen_string_literal: true

# Copyright (c) 2025-2027, didier Belot :)

# https://stackoverflow.com/a/2157556/6615134

module ElxApp
  ##
  # Read data at end of the file (after __END__ marker)
  #
  module FileDataReader
    def self.from(filename)
      data = String.new
      File.open(filename) do |f|
        loop do
          line = f.gets
          break if line.nil? || line.match(/^__END__$/)
        end
        while (line = f.gets)
          data << line
        end
      end
      data
    end
  end
end