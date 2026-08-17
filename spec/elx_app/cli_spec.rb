# frozen_string_literal: true

require "logger"
require "tmpdir"
require "timeout"

require "elx_app"
require "elx_app/cli"

module ElxApp
  RSpec.describe Cli do
    let(:logger) { instance_double(Logger) }
    let(:cli) { described_class.new(logger: logger) }
    let(:expected_string1) { "This is a Ruby one liner.\n" }
    let(:one_liner1) { "puts '#{expected_string1.chomp}'" }
    let(:cmd1) { %w[ruby -e] << one_liner1 }
    let(:cmd2) { %w[grep -w Ruby] }

    before do
      allow(logger).to receive(:add)
      allow(logger).to receive(:info)
      allow(logger).to receive(:debug)
      allow(logger).to receive(:warn)
      allow(logger).to receive(:error)
    end

    describe "#run" do
      context "when there is no error" do
        it "returns output of a basic shell command" do
          expect(cli.run("pwd").chomp).to eq(Dir.pwd)
        end

        it "splits a quoted command string without invoking a shell" do
          expect(cli.run("ruby -e \"puts 'safe command'\"")).to eq("safe command\n")
        end

        it "returns output of a ruby one-liner" do
          expect(cli.run(cmd1)).to eq(expected_string1)
        end

        it "passes along ENV variables" do
          text = "This is working\n"
          env = { "RSPEC_ENV_TEST" => text.chomp }
          _cli = described_class.new(env: env, logger: logger)
          expect(_cli.run(%w[ruby -e], "puts ENV['RSPEC_ENV_TEST']")).to eq(text)
        end

        it "logs cmdline to logger with debug" do
          cli.run(%w[echo Hello, World!])
          expect(logger).to have_received(:debug).with(/Cli::run echo Hello, World!/)
        end
      end

      context "when there is a failure or error" do
        it "raises appropriate error" do
          expect { cli.run("false") }.to raise_error(CliError, /Command failed/)
        end

        it "logs the failure" do
          expect { cli.run("false") }.to raise_error(CliError)
          expect(logger).to have_received(:error)
        end

        it "handles empty command" do
          expect { cli.run("") }.to raise_error(CliError, /Empty command/)
        end
      end

      context "with log_return" do
        it "logs command and output to logger with debug" do
          cli.run(%w[echo Hello, World!], log_return: true)
          expect(logger).to have_received(:debug).with(/Cli::run echo Hello, World!/).ordered
          expect(logger).to have_received(:debug).with(a_string_including("Hello, World!")).at_least(:once)
        end
      end

      context "with timeout" do
        it "executes command within timeout" do
          result = cli.run(%w[echo Hello], timeout: 5)
          expect(result.chomp).to eq("Hello")
        end

        it "raises Timeout::Error when command exceeds timeout" do
          expect do
            cli.run(%w[sleep 2], timeout: 0.1)
          end.to raise_error(Timeout::Error)
        end

        it "sets appropriate error message on timeout" do
          cli.run(%w[sleep 2], timeout: 0.1)
        rescue Timeout::Error
          expect(cli.error).to eq("Command timed out after 0.1 seconds")
          expect(cli.status).to be_nil
        end
      end
    end

    describe "#pipeline" do
      let(:cmd1) { %w[ls spec/elx_app] }
      let(:cmd2) { %w[grep cli_spec.rb] }

      context "when no error or failure" do
        it "runs commands in pipes" do
          expect(cli.pipeline(cmd1, cmd2).chomp).to eq("cli_spec.rb")
        end

        it "logs with debug" do
          cli.pipeline(cmd1, cmd2)
          expect(logger).to have_received(:debug).with(%r{Cli::pipeline \[ls spec/elx_app \| grep cli_spec\.rb\]})
        end

        it "accepts a string with pipe character" do
          expect(cli.pipeline("ls spec/elx_app | grep cli_spec.rb | wc -l").chomp).to eq("1")
        end
      end

      context "when error or failure" do
        it "ensures having enough commands" do
          expect { cli.pipeline("ls -alh") }.to raise_error(CliError, /Pipeline requires at least 2 commands/)
        end

        it "raises appropriate error for non-existent command" do
          bad = %w[greep Ruby]
          expect do
            cli.pipeline(cmd1, bad)
          end.to raise_error(CliError, /Pipeline failed: No such file or directory - greep/)
        end

        it "logs error" do
          bad = %w[greep Ruby]
          expect { cli.pipeline(cmd1, bad) }.to raise_error(CliError)
          expect(logger).to have_received(:error)
        end

        it "returns empty string and logs error when raise_on_error is false" do
          bad = %w[greep Ruby]
          result = cli.pipeline(cmd1, bad, raise_on_error: false)
          expect(result).to eq("")
          expect(logger).to have_received(:debug).with(/Cli::pipeline/)
          expect(logger).to have_received(:debug).with(/Pipeline failed: No such file or directory - greep/)
        end
      end

      it "handles Errno::ENOENT error" do
        expect(logger).to receive(:public_send).with("debug", /Pipeline failed/)
        expect(cli.pipeline("ls | nonexistent_cmd", log_level: "debug", raise_on_error: false)).to eq("")
      end

      it "raises CliError for Errno::ENOENT when raise_on_error is true" do
        bad_pipeline = "ls | nonexistent_cmd"
        expect do
          cli.pipeline(bad_pipeline)
        end.to raise_error(CliError, /Pipeline failed: No such file or directory - nonexistent_cmd/)
        expect(logger).to have_received(:error)
      end

      it "handles pipeline failure when a command returns non-zero exit code" do
        pipeline = ["echo 'no match here'", "grep 'nonexistent'"]
        expect { cli.pipeline(*pipeline) }.to raise_error(CliError, /Pipeline failed:.*exit 1/)
        expect(logger).to have_received(:error)
      end
    end

    context "with timeout" do
      it "executes pipeline within timeout" do
        result = cli.pipeline(%w[echo Hello], %w[cat], timeout: 5)
        expect(result.chomp).to eq("Hello")
      end

      it "raises Timeout::Error when pipeline exceeds timeout" do
        expect do
          cli.pipeline(%w[sleep 2], %w[cat], timeout: 0.1)
        end.to raise_error(Timeout::Error)
      end

      it "sets appropriate error message on pipeline timeout" do
        cli.pipeline(%w[sleep 2], %w[cat], timeout: 0.1)
      rescue Timeout::Error
        expect(cli.error).to eq("Pipeline timed out after 0.1 seconds")
        expect(cli.status).to be_nil
      end
    end

    describe "#split_commands" do
      it "handles complex pipe-separated string" do
        command = "ls -l | grep spec | wc -l"
        result = cli.send(:split_commands, [command])
        expect(result).to eq([%w[ls -l], %w[grep spec], %w[wc -l]])
      end
    end

    describe "#empty_output" do
      it "returns an empty UTF-8 string" do
        expect(cli.send(:empty_output)).to eq("")
        expect(cli.send(:empty_output).encoding).to eq(Encoding::UTF_8)
      end
    end

    describe "#handle_pipeline_failure" do
      it "logs and returns empty string when raise_on_error is false" do
        statuses = [double("status", value: double(success?: false, to_s: "exit 1"))]
        expect(logger).to receive(:debug).with(/Pipeline failed: .*exit 1/)
        result = cli.send(:handle_pipeline_failure, statuses, false, :debug)
        expect(result).to eq("")
      end
    end

    describe "#cleanup_processes" do
      it "initializes with empty running_processes array" do
        expect(cli.running_processes).to eq([])
      end

      it "returns early when no running processes" do
        expect(logger).not_to receive(:debug)
        cli.cleanup_processes
      end

      it "logs cleanup when processes exist" do
        cli.instance_variable_set(:@running_processes, [12_345])
        allow(Process).to receive(:kill).and_raise(Errno::ESRCH)
        expect(logger).to receive(:debug).with("Cleaning up 1 running processes")
        cli.cleanup_processes
      end

      it "handles process termination gracefully" do
        pid = 12_345
        cli.instance_variable_set(:@running_processes, [pid])

        expect(Process).to receive(:kill).with("TERM", pid).ordered
        allow(Process).to receive(:kill).with(0, pid).and_raise(Errno::ESRCH)
        expect(logger).to receive(:debug).with("Cleaning up 1 running processes")
        expect(logger).to receive(:debug).with("Sent SIGTERM to process #{pid}")
        expect(logger).to receive(:debug).with("Process #{pid} terminated gracefully")

        cli.cleanup_processes(grace_period: 0.1)
        expect(cli.running_processes).to be_empty
      end

      it "force kills unresponsive processes" do
        pid = 12_345
        cli.instance_variable_set(:@running_processes, [pid])

        expect(Process).to receive(:kill).with("TERM", pid).ordered
        expect(Process).to receive(:kill).with(0, pid).at_least(:once) # Check if still running
        expect(Process).to receive(:kill).with("KILL", pid).ordered
        expect(logger).to receive(:debug).with("Cleaning up 1 running processes")
        expect(logger).to receive(:debug).with("Sent SIGTERM to process #{pid}")
        expect(logger).to receive(:warn).with("Force killed process #{pid}")

        cli.cleanup_processes(grace_period: 0.1)
        expect(cli.running_processes).to be_empty
      end

      it "handles permission errors gracefully" do
        pid = 12_345
        cli.instance_variable_set(:@running_processes, [pid])

        allow(Process).to receive(:kill).with("TERM", pid).and_raise(Errno::EPERM)
        allow(Process).to receive(:kill).with(0, pid).and_raise(Errno::ESRCH)
        expect(logger).to receive(:debug).with("Cleaning up 1 running processes")
        expect(logger).to receive(:warn).with("No permission to terminate process #{pid}")
        expect(logger).to receive(:debug).with("Process #{pid} terminated gracefully")

        cli.cleanup_processes(grace_period: 0.1)
        expect(cli.running_processes).to be_empty
      end

      it "handles permission errors during force kill" do
        pid = 12_345
        cli.instance_variable_set(:@running_processes, [pid])

        expect(Process).to receive(:kill).with("TERM", pid).ordered
        expect(Process).to receive(:kill).with(0, pid).at_least(:once) # Check if still running
        allow(Process).to receive(:kill).with("KILL", pid).and_raise(Errno::EPERM)
        expect(logger).to receive(:debug).with("Cleaning up 1 running processes")
        expect(logger).to receive(:debug).with("Sent SIGTERM to process #{pid}")
        expect(logger).to receive(:warn).with("No permission to force kill process #{pid}")

        cli.cleanup_processes(grace_period: 0.1)
        expect(cli.running_processes).to be_empty
      end
    end

    describe "#execute_with_timeout" do
      it "executes command successfully within timeout" do
        cmd = %w[echo test]
        cli.send(:execute_with_timeout, cmd, 5, {})
        expect(cli.output.chomp).to eq("test")
        expect(cli.status.success?).to be true
      end

      it "raises Timeout::Error and sets error message" do
        cmd = %w[sleep 2]
        expect do
          cli.send(:execute_with_timeout, cmd, 0.1, {})
        end.to raise_error(Timeout::Error)
        expect(cli.error).to eq("Command timed out after 0.1 seconds")
        expect(cli.status).to be_nil
      end
    end

    describe "#execute_pipeline_with_timeout" do
      it "executes pipeline successfully within timeout" do
        cmds = [%w[echo test], ["cat"]]
        result = cli.send(:execute_pipeline_with_timeout, cmds, 5, true, "debug", {})
        expect(result.chomp).to eq("test")
      end

      it "raises Timeout::Error and sets error message" do
        cmds = [%w[sleep 2], ["cat"]]
        expect do
          cli.send(:execute_pipeline_with_timeout, cmds, 0.1, true, "debug", {})
        end.to raise_error(Timeout::Error)
        expect(cli.error).to eq("Pipeline timed out after 0.1 seconds")
        expect(cli.status).to be_nil
      end
    end

    describe "#kill_process_on_timeout" do
      it "handles StandardError during process cleanup" do
        pid = 12_345
        allow(Process).to receive(:kill).with("TERM", pid)
        allow(cli).to receive(:sleep)
        allow(Process).to receive(:kill).with("KILL", pid).and_raise(StandardError, "Unknown error")

        # Should not raise error, just silently handle it
        expect { cli.send(:kill_process_on_timeout, pid) }.not_to raise_error
      end
    end

    describe "#cleanup_pipeline_processes" do
      it "handles StandardError during pipeline cleanup" do
        pids = [12_345, 12_346]
        allow(Process).to receive(:kill).with("TERM", 12_345)
        allow(cli).to receive(:sleep)
        allow(Process).to receive(:kill).with("KILL", 12_345).and_raise(StandardError, "Unknown error")
        allow(Process).to receive(:kill).with("TERM", 12_346).and_raise(Errno::ESRCH)

        # Should not raise error, just silently handle it
        expect { cli.send(:cleanup_pipeline_processes, pids) }.not_to raise_error
      end
    end
  end
end
