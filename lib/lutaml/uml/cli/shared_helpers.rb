# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      # SharedHelpers provides the utilities every repository command needs
      # — repository loading and path normalization — following the DRY
      # principle.
      module SharedHelpers
        # Fail unless the path names an existing .lur package
        #
        # XMI and QEA sources are parsed by the companion `ea` gem; the
        # commands here read LUR packages only.
        #
        # @param path [String] Path to check
        # @return [nil]
        # @raise [Thor::Error] If the file is missing or is not a .lur
        #   package
        def require_lur_package!(path)
          unless File.exist?(path)
            raise Thor::Error, "Package file not found: #{path}"
          end
          return if File.extname(path).downcase == ".lur"

          raise Thor::Error, "#{path} is not a .lur package. The uml " \
                             "commands read LUR packages; XMI and QEA " \
                             "sources are parsed by the ea gem."
        end

        # Load repository from LUR package
        #
        # @param lur_path [String] Path to LUR package file
        # @return [Lutaml::UmlRepository::Repository] Loaded repository
        # @raise [Thor::Error] If the package cannot be loaded
        def load_repository(lur_path)
          require_lur_package!(lur_path)
          OutputFormatter.progress("Loading repository from #{lur_path}")
          repository = Lutaml::UmlRepository::Repository.from_package(lur_path)
        rescue Thor::Error
          raise
        rescue StandardError => e
          OutputFormatter.progress_abort
          raise Thor::Error, "Failed to load repository: #{e.message}"
        else
          OutputFormatter.progress_done
          repository
        end

        # Run a command body, reporting every failure as one CLI error
        #
        # A Thor::Error already carries the message to show; an
        # ArgumentError is a rejected argument and is shown as is; any
        # other error is reported under the command's own label. An
        # unfinished progress line is closed first, so the error is never
        # appended to it.
        #
        # @param label [String] Command label used in the error message
        # @yield [void] Command body
        # @return [Object] Value of the block
        # @raise [Thor::Error] If the block raises
        def guard(label)
          yield
        rescue Thor::Error
          OutputFormatter.progress_abort
          raise
        rescue ArgumentError => e
          OutputFormatter.progress_abort
          raise Thor::Error, e.message
        rescue StandardError => e
          OutputFormatter.progress_abort
          raise Thor::Error, "#{label} failed: #{e.message}"
        end

        # Normalize path syntax
        #
        # Converts :: or <RepositoryRoot>:: to ModelRoot
        #
        # @param path [String, nil] Path to normalize
        # @return [String] Normalized path
        def normalize_path(path)
          return "ModelRoot" if path.nil? || path.empty?
          return "ModelRoot" if ["::", "<RepositoryRoot>"].include?(path)

          path = path.sub(/^::/, "ModelRoot::")
          path.sub(/^<RepositoryRoot>::/, "ModelRoot::")
        end

        # Fail unless the output format is one of the supported formats
        #
        # @param format [String] Requested format
        # @param formats [Array<String>] Supported formats
        # @return [nil]
        # @raise [Thor::Error] If the format is not supported
        def require_format!(format, formats)
          return if formats.include?(format.to_s.downcase)

          raise Thor::Error, "Unknown output format: #{format} " \
                             "(#{formats.join('|')})"
        end
      end
    end
  end
end
