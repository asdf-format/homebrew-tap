class Ds9Asdf < Formula
  desc "SAOImageDS9 astronomical imaging tool with ASDF file support (preview)"
  homepage "https://github.com/embray/SAOImageDS9/tree/libasdf-support"
  url "https://github.com/embray/SAOImageDS9/archive/5c36533a8de3bb6728379deded80de2aec609adc.tar.gz"
  version "8.8-asdf.1"
  sha256 "15d0cff908aa9879e3b711c95320b3026a3c4558e7d81b46ca43a1e63c11817c"
  license "GPL-3.0-or-later"
  head "https://github.com/embray/SAOImageDS9.git", branch: "libasdf-support"

  bottle do
    root_url "https://github.com/asdf-format/homebrew-tap/releases/download/ds9-asdf-8.8-asdf.1"
    sha256 cellar: :any, arm64_tahoe:  "a44a884e79816e02a5c8fe4b3b898a8d3d1eccd2da55cb5593784590242e46a3"
    sha256 cellar: :any, x86_64_linux: "c37e6b927a21bca85da3372414d45b694ebe79568ffd75d37a12657161268eab"
  end

  depends_on "pkgconf" => :build
  depends_on "zip" => :build
  depends_on "libasdf"
  depends_on "libfyaml"
  depends_on "libxml2"
  depends_on "libxslt"
  depends_on "openssl@3"

  on_linux do
    depends_on "xorg-server" => :test
    depends_on "fontconfig"
    depends_on "freetype"
    depends_on "libx11"
    depends_on "libxft"
    depends_on "libxscrnsaver"
  end

  def install
    # Most of what else ds9 needs, Tcl/Tk included, is vendored and built
    # statically by its own Makefiles, which run `make -j` themselves.
    ENV.deparallelize
    # AST generates `ast.h` by preprocessing with `-I/tmp/makeh-*`, which the
    # compiler shims drop as outside the build, so keep that directory here.
    # This is already fixed upstream in recent AST:
    # https://github.com/Starlink/ast/pull/90
    inreplace "ast/makeh", '"/tmp/makeh-', '"makeh-'
    # Use Homebrew's OpenSSL, needed only by tcltls, rather than spending half
    # the build compiling the vendored copy.
    openssl = Formula["openssl@3"]
    inreplace %w[unix/Makefile.in macos/Makefile.in], /^\topenssl \\\n/, ""
    inreplace "make.include" do |s|
      s.gsub! "--with-openssl-dir=$(prefix)/openssl --enable-static-ssl", "--with-openssl-dir=#{openssl.opt_prefix}"
      s.gsub! "--with-openssl-libdir=$(prefix)/openssl", ""
    end
    inreplace %w[ds9/unix/Makefile.in ds9/macos/Makefile.in], %r{-L ?\$\(prefix\)/openssl}, "-L#{openssl.opt_lib}"
    # Bundle only tkcon's script rather than its whole configured source
    # directory, etc.  This is fixed upstream already in
    # https://github.com/SAOImageDS9/SAOImageDS9/pull/521
    inreplace "ds9/make.include", "$(LIBDIR)/tkcon\t: $(prefix)/tkcon\n",
                                  "$(LIBDIR)/tkcon\t: $(prefix)/tkcon/tkcon.tcl\n\tmkdir -p \"$@\"\n"
    system OS.mac? ? "macos/configure" : "unix/configure"
    system "make"

    bin.install Dir["bin/xpa*"]
    man1.install Dir["man/man1/*"]
    if OS.mac?
      prefix.install "bin/SAOImageDS9.app"
      bin.write_exec_script prefix/"SAOImageDS9.app/Contents/MacOS/ds9"
    else
      bin.install "bin/ds9"
    end
  end

  def caveats
    on_macos do
      <<~EOS
        To launch DS9 from Finder, Launchpad or Spotlight, link it into
        /Applications:
          ln -sf #{opt_prefix}/SAOImageDS9.app /Applications/
      EOS
    end
  end

  test do
    # DS9 has no true headless mode (it always requires a display server, alas)
    # but brew's test sandbox denies requesting a display on macOS, so we can't
    # do the test here.  See instead .github/workflows/tests.yml
    assert_path_exists prefix/"SAOImageDS9.app/Contents/MacOS/ds9" if OS.mac?
    return if OS.mac?

    xvfb = spawn Formula["xorg-server"].bin/"Xvfb", ":1"
    ENV["DISPLAY"] = ":1"
    sleep 2

    # A 64x32 float32 ramp, written as ASDF by hand as in `sourcextractor-asdf`.
    pixels = Array.new(64 * 32, &:to_f)
    data = pixels.pack("e*")
    # Magic, header size, flags, compression, allocated/used/data sizes, checksum.
    block_header = [0xd3, "BLK", 48, 0, 0, *([data.bytesize] * 3)].pack("Ca3nNNQ>3x16")
    (testpath/"image.asdf").binwrite <<~YAML.b + block_header + data
      #ASDF 1.0.0
      #ASDF_STANDARD 1.6.0
      %YAML 1.1
      %TAG ! tag:stsci.edu:asdf/
      --- !core/asdf-1.1.0
      data: !core/ndarray-1.1.0 {source: 0, datatype: float32, byteorder: little, shape: [32, 64]}
      ...
    YAML

    # Round-trip the ASDF image to FITS, whose data is big-endian after the header.
    system bin/"ds9", "-asdf", "image.asdf", "-save", "fits", "image.fits", "-exit"
    fits = (testpath/"image.fits").binread
    assert_match(/NAXIS1\s*=\s*64\b/, fits[0, 2880])
    assert_equal pixels.pack("g*"), fits[2880, data.bytesize]
  ensure
    Process.kill("TERM", xvfb) if xvfb
  end
end
