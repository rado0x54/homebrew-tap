class Minisatip < Formula
  desc "SAT>IP server with HDHomeRun emulation, userspace DVB drivers, and macOS support"
  homepage "https://github.com/rado0x54/minisatip"
  version "0.2.4"
  license "GPL-2.0-or-later"

  # The release binary is built with libdvbcsa, libsrt, libhdhomerun, and
  # OpenSSL statically linked (see .github/workflows/userspace-dvb-binaries.yml
  # in the upstream repo). Only system libs (libSystem, libc++) are dynamic,
  # so no `depends_on` is needed here.

  on_macos do
    on_arm do
      url "https://github.com/rado0x54/minisatip/releases/download/v#{version}/minisatip-userspace-dvb-arm64-darwin.zip"
      sha256 "8e6883a0c042585894e6a57c2cf02170196b64dff3ce4248d0d0499652376639"
    end
  end

  on_linux do
    on_arm do
      url "https://github.com/rado0x54/minisatip/releases/download/v#{version}/minisatip-userspace-dvb-aarch64-linux.zip"
      sha256 "be1149d9595c8a16ca29ce0ceb8d930f3de86f84dd1d1f57be14e4ca7a4c7453"
    end
    on_intel do
      url "https://github.com/rado0x54/minisatip/releases/download/v#{version}/minisatip-userspace-dvb-x86_64-linux.zip"
      sha256 "80b9021767c60c6a22a563ac6b17abb7c0fe9393689afa55979ccbc2f6e204d8"
    end
  end

  def install
    bin.install "minisatip"
    pkgshare.install "html"
    # The release zip ships a firmware/README.txt explaining where to
    # source DVB chip-driver blobs. Install that as a docs reference;
    # don't ship the directory itself — users who need DVB firmware
    # manage it under var/, which survives brew upgrade.
    doc.install "firmware/README.txt" => "firmware-README.txt"
    (var/"lib/minisatip/firmware").mkpath
    (var/"cache/minisatip").mkpath
  end

  def caveats
    <<~EOS
      Web UI assets are installed at:
        #{opt_pkgshare}/html

      Firmware blobs for userspace DVB hardware go in:
        #{var}/lib/minisatip/firmware  (preserved across brew upgrade)

      See #{opt_share}/doc/minisatip/firmware-README.txt for blob sources.

      The launchd service binds non-privileged ports (no sudo required):
        HTTP/UI: http://localhost:9080
        RTSP:    rtsp://localhost:9554

      Run as a launchd service (paths + ports baked in):

        brew services start minisatip

      Or run directly:

        minisatip -R #{opt_pkgshare}/html \\
          --firmware-dir #{var}/lib/minisatip/firmware \\
          --cache-dir #{var}/cache/minisatip \\
          -x 9080 -y 9554

      If your SAT>IP client doesn't auto-discover via SSDP, point it at
      port 9554 (RTSP) directly. Override with -x / -y as needed.
    EOS
  end

  service do
    # -f / --foreground is mandatory under launchd: minisatip's default
    # is to fork-and-detach, which would orphan the daemon and make
    # launchctl think the service exited cleanly (so KeepAlive can't
    # restart it). With -f, the process launchd spawned IS the daemon.
    #
    # -l general turns on LOG_GENERAL (bit 0) so the LOG() calls that
    # cover device discovery, firmware resolution, adapter bring-up,
    # and similar non-error informational messages are written. With
    # the default opts.log = 0, those go silent and you only see
    # LOG0() lines (version banner + "Initializing with N devices"),
    # which makes diagnosing "no tuners found" very hard.
    run [
      opt_bin/"minisatip",
      "-f",
      "-l", "general",
      "-R", opt_pkgshare/"html",
      "--firmware-dir", var/"lib/minisatip/firmware",
      "--cache-dir", var/"cache/minisatip",
      "-x", "9080",
      "-y", "9554"
    ]
    keep_alive true
    log_path var/"log/minisatip.log"
    error_log_path var/"log/minisatip.err.log"
  end

  test do
    # Published assets can be built before the release tag exists.
    assert_match "minisatip version ", shell_output("#{bin}/minisatip --version 2>&1")
  end
end
