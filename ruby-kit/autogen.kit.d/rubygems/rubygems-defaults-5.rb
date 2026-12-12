# frozen_string_literal: true

# M.A.R.K. defaults for rubygems 3.x
#
# Keep /usr owned by the package manager: gems installed manually with
# "gem install" as root go to /usr/local.

module Gem
  class << self
    def local_gems_dir
      RbConfig::CONFIG['sitelibdir'].gsub('site_ruby', 'gems')
    end

    def local_bindir
      Process.euid.zero? ? '/usr/local/bin' : File.join(user_home, 'bin')
    end

    def local_dir
      local_gems_dir.gsub('/usr', '/usr/local')
    end

    def local_install_dir
      Process.euid.zero? ? local_dir : user_dir
    end

    undef :default_path
    def default_path
      path = []
      path << user_dir if user_home && File.exist?(user_home)
      path << default_dir
      path << vendor_dir if vendor_dir && File.directory?(vendor_dir)
      path << local_dir
      path << local_gems_dir
    end

    undef :operating_system_defaults
    def operating_system_defaults
      options = "--install-dir #{local_install_dir} --bindir #{local_bindir}"

      {
        'install' => options,
        'uninstall' => options,
        'update' => options
      }
    end
  end
end
