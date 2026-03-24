# ElxApp

A simple gem to be used as a framework when creating a new ruby CLI application

## Installation

Add this line to your application's `Gemfile`:

```ruby
gem "elx_app", git: "git@git-ha:elx_app.git", branch: "master"
```

then execute 
```sh
bundle install
```

## Usage

Let's say you created a new gem called `my_tools`, with a basic gem folder structure:
```
my_tools
├── bin
│   ├── console
│   └── setup
├── exe
├── lib
│   ├── my_tools
│   │   └── version.rb
│   └── my_tools.rb
└── spec
    ├── my_tools_spec.rb
    ├── spec_helpers.rb
    └── unit
```

In following descriptions, the first level `my_tools` folder won't be stated each time,
as it is your gem root folder, from where you look at your gem content.

### Creating a new `hello` App

This `hello` app will be in `exe/hello`

#### Extends the gem Config if you need a customized config

`lib/my_tools/hello_config.rb`:
```
# frozen_string_literal: true

require "my_tools/config"

module MyTools
  # Specialized config for hello app
  class HelloConfig < ElxApp::Config
    # your HelloConfig code here...
  end
end
```

#### Extends the gem Options if you need a customized options

`lib/my_tools/hello_options.rb`:
```
# frozen_string_literal: true

require "my_tools/options"

module MyTools
  # Specialized options for hello app
  class HelloOptions < ElxApp::Options
    # your HelloOptions code here...
  end
end

```

### Extend the gem App when creating a new app:

#### Either in a `lib/my_tools/hello_app.rb`:
```
# frozen_string_literal: true

require "my_tools/options"

module MyTools
  # HelloApp application description
  class HelloApp < ElxApp::App
    # your HelloApp code here...
  end
end
```

#### Or directly in your app code:

`exe/hello`:
```
#!/usr/bin/env ruby

require "lib/my_tools/app"

module MyTools
  # HelloApp application description
  class HelloApp < MyApp::App
    # your HelloApp code here...
  end
end

ME = File.basename $PROGRAM_NAME
VERSION = MyTools::VERSION

def main
  app_options = MyTools::HelloOptions.new(app: ME, version: VERSION)
  app = MyTools::HelloApp.new(options: app_options)
  app.on_parse do |_o, options, args|
    options.load_default_config unless options.config
    raise "Missing a config file" unless options.config

    app.setup(args)
  end
  app.parse(ARGV)
  app.run
rescue StandardError => e
  app.logger&.error("Error: #{e.message}")
  puts e.message
  quit(status: false)
end

main if $PROGRAM_NAME == __FILE__

```


## Development

After checking out the repo, run `bin/setup` to install dependencies. Then, run `rake spec` to run the tests. You can also run `bin/console` for an interactive prompt that will allow you to experiment.

To install this gem onto your local machine, run `bundle exec rake install`. To release a new version, update the version number in `version.rb`, and then run `bundle exec rake release`, which will create a git tag for the version, push git commits and the created tag, and push the `.gem` file to [rubygems.org](https://rubygems.org).

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/[USERNAME]/elx_app.

## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).
