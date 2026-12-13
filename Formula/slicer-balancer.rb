class SlicerBalancer < Formula
  desc "Load balancer for OrcaSlicer slicing servers"
  homepage "https://github.com/antialias/slicer-balancer"
  url "https://registry.npmjs.org/slicer-balancer/-/slicer-balancer-0.1.0.tgz"
  sha256 "237dc5b24213e45656f0c4e1626a91519b3f92ff46c4e6a15e3f55fc12bca558"
  license "MIT"

  depends_on "node"

  def install
    system "npm", "install", *std_npm_args
    # Homebrew's node, whatever is first on PATH (launchd's PATH for brew services has none).
    bin.env_script_all_files libexec/"bin", PATH: "#{Formula["node"].opt_bin}:$PATH"
    etc.install libexec/"lib/node_modules/slicer-balancer/deploy/example/slicer-balancer.env"
  end

  def post_install
    (var/"slicer-balancer").mkpath
  end

  def caveats
    <<~EOS
      Set your workers in
        #{etc}/slicer-balancer.env
      then start it with
        brew services start slicer-balancer
      It listens on port 3000 and keeps its job store in #{var}/slicer-balancer/data.
      A worker to put behind it: https://github.com/antialias/slicer-balancer/tree/main/worker
    EOS
  end

  service do
    run [opt_bin/"slicer-balancer", "--env-file", etc/"slicer-balancer.env"]
    keep_alive true
    working_dir var/"slicer-balancer"
    log_path var/"log/slicer-balancer.log"
    error_log_path var/"log/slicer-balancer.log"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/slicer-balancer --version")

    port = free_port
    (testpath/"test.env").write <<~EOS
      SLICER_WORKERS=a
      SLICER_WORKER_A_URL=http://127.0.0.1:9
      PORT=#{port}
    EOS
    pid = spawn bin/"slicer-balancer", "--env-file", testpath/"test.env"
    begin
      sleep 3
      assert_match "200", shell_output("curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:#{port}/health")
      assert_path_exists testpath/"data/dispatch.sqlite"
    ensure
      Process.kill("TERM", pid)
      Process.wait(pid)
    end
  end
end
