//
//  ViewController.swift
//  Demo
//
//  Created by CHIEH-TING HSU on 2025/11/12.
//

import UIKit
import AVFoundation

class ViewController: UIViewController {

    // MARK: - UI
    private let scoreLabel = UILabel()
    private let timerLabel = UILabel()
    private let startStopButton = UIButton(type: .system)
    private let resetButton = UIButton(type: .system)
    private let gridContainer = UIStackView()

    // 3x3 buttons (holes)
    private var holeButtons: [UIButton] = []

    // MARK: - Game Config
    private let rows = 3
    private let columns = 3
    private let gameDuration: TimeInterval = 20
    private let moleUpDurationRange: ClosedRange<Double> = 0.6...1.2
    private let spawnIntervalRange: ClosedRange<Double> = 0.4...0.9

    // MARK: - Game State
    private var score = 0 { didSet { updateScoreLabel() } }
    private var timeRemaining: TimeInterval = 20 { didSet { updateTimerLabel() } }
    private var isPlaying = false { didSet { updateControls() } }
    private var activeMoleIndex: Int? { didSet { updateHolesAppearance() } }
    private var lastSpawnDate: Date = .now
    private var nextSpawnDelay: TimeInterval = 0.7
    private var moleHideWorkItem: DispatchWorkItem?

    // Timers
    private var gameTimer: Timer?
    
    // Music player
    let player = AVPlayer()

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        layoutUI()
        updateScoreLabel()
        updateTimerLabel()
        updateControls()
        
    // MARK: Background Music
        let url = #bundle.url(forResource: "打地鼠", withExtension: "mp3")!
        let playerItem = AVPlayerItem(url: url)
        player.replaceCurrentItem(with: playerItem)
        player.play()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        stopGame()
    }

    // MARK: - UI Setup
    private func setupUI() {
        view.backgroundColor = .systemBackground

        // Score label
        scoreLabel.font = .preferredFont(forTextStyle: .title2)
        scoreLabel.textColor = .label

        // Timer label
        timerLabel.font = .monospacedDigitSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .title3).pointSize, weight: .regular)
        timerLabel.textColor = .secondaryLabel
        timerLabel.textAlignment = .right

        // Buttons
        startStopButton.setTitle("開始", for: .normal)
        startStopButton.titleLabel?.font = .preferredFont(forTextStyle: .title3)
        startStopButton.addTarget(self, action: #selector(startStopTapped), for: .touchUpInside)

        resetButton.setTitle("重置", for: .normal)
        resetButton.titleLabel?.font = .preferredFont(forTextStyle: .title3)
        resetButton.addTarget(self, action: #selector(resetTapped), for: .touchUpInside)

        // Top bar stack
        let topBar = UIStackView(arrangedSubviews: [scoreLabel, UIView(), timerLabel])
        topBar.axis = .horizontal
        topBar.alignment = .center
        topBar.spacing = 8

        // Control bar
        let controlBar = UIStackView(arrangedSubviews: [startStopButton, resetButton, UIView()])
        controlBar.axis = .horizontal
        controlBar.alignment = .center
        controlBar.spacing = 12

        // Grid container (vertical stack of rows)
        gridContainer.axis = .vertical
        gridContainer.alignment = .fill
        gridContainer.distribution = .fillEqually
        gridContainer.spacing = 12

        // Build 3x3 buttons
        holeButtons = []
        for r in 0..<rows {
            let rowStack = UIStackView()
            rowStack.axis = .horizontal
            rowStack.alignment = .fill
            rowStack.distribution = .fillEqually
            rowStack.spacing = 12
            for c in 0..<columns {
                let index = r * columns + c
                let button = makeHoleButton(index: index)
                holeButtons.append(button)
                rowStack.addArrangedSubview(button)
            }
            gridContainer.addArrangedSubview(rowStack)
        }

        // Root vertical stack
        let root = UIStackView(arrangedSubviews: [topBar, gridContainer, controlBar])
        root.axis = .vertical
        root.alignment = .fill
        root.spacing = 16

        view.addSubview(root)
        root.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            root.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            root.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            root.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            root.bottomAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),

            // Keep grid square by constraining its height to its width
            gridContainer.heightAnchor.constraint(equalTo: gridContainer.widthAnchor)
        ])
    }

    private func layoutUI() {
        // Nothing additional; constraints are set in setupUI
    }

    private func makeHoleButton(index: Int) -> UIButton {
        let button = UIButton(type: .system)
        button.tag = index
        button.layer.cornerCurve = .continuous
        button.layer.cornerRadius = 16
        button.layer.borderWidth = 2
        button.layer.borderColor = UIColor.brown.withAlphaComponent(0.5).cgColor
        button.backgroundColor = UIColor.brown.withAlphaComponent(0.15)
        button.tintColor = .brown
        button.titleLabel?.font = .preferredFont(forTextStyle: .title2)
        button.setTitle("", for: .normal)
        button.addTarget(self, action: #selector(holeTapped(_:)), for: .touchUpInside)
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 60).isActive = true
        return button
    }

    private func updateHolesAppearance() {
        for (i, button) in holeButtons.enumerated() {
            if activeMoleIndex == i {
                // Prefer cute mole asset; fallback to SF Symbol if missing
                if let image = UIImage(named: "moleCute") {
                    button.setImage(image.withRenderingMode(.alwaysOriginal), for: .normal)
                    button.imageView?.contentMode = .scaleAspectFit
                    button.contentVerticalAlignment = .fill
                    button.contentHorizontalAlignment = .fill
                    button.imageEdgeInsets = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
                    button.setTitle(nil, for: .normal)
                    button.tintColor = .brown
                } else {
                    let config = UIImage.SymbolConfiguration(pointSize: 28, weight: .bold)
                    let fallback = UIImage(systemName: "hare.fill", withConfiguration: config)
                    button.setImage(fallback, for: .normal)
                    button.setTitle("打我!", for: .normal)
                    button.tintColor = .brown
                }
                button.backgroundColor = UIColor.brown.withAlphaComponent(0.25)
                button.layer.borderColor = UIColor.brown.cgColor
            } else {
                button.setImage(nil, for: .normal)
                button.imageView?.contentMode = .scaleAspectFit
                button.contentVerticalAlignment = .center
                button.contentHorizontalAlignment = .center
                button.imageEdgeInsets = .zero
                button.setTitle("", for: .normal)
                button.tintColor = .brown
                button.backgroundColor = UIColor.brown.withAlphaComponent(0.15)
                button.layer.borderColor = UIColor.brown.withAlphaComponent(0.5).cgColor
            }
        }
    }

    private func updateScoreLabel() {
        scoreLabel.text = "分數: \(score)"
    }

    private func updateTimerLabel() {
        let secs = Int(ceil(timeRemaining))
        timerLabel.text = "剩餘: \(secs)s"
        timerLabel.textColor = secs <= 5 && isPlaying ? .systemRed : .secondaryLabel
    }

    private func updateControls() {
        startStopButton.setTitle(isPlaying ? "停止" : "開始", for: .normal)
        startStopButton.tintColor = isPlaying ? .systemRed : .systemGreen
    }

    // MARK: - Actions
    @objc private func startStopTapped() {
        isPlaying ? stopGame() : startGame()
    }

    @objc private func resetTapped() {
        resetGame()
    }

    @objc private func holeTapped(_ sender: UIButton) {
        whack(index: sender.tag)
    }

    // MARK: - Game Logic
    private func startGame() {
        guard !isPlaying else { return }
        score = 0
        timeRemaining = gameDuration
        isPlaying = true
        scheduleNextSpawn()
        startTimer()
    }

    private func stopGame() {
        isPlaying = false
        activeMoleIndex = nil
        moleHideWorkItem?.cancel()
        moleHideWorkItem = nil
        gameTimer?.invalidate()
        gameTimer = nil
    }

    private func resetGame() {
        stopGame()
        score = 0
        timeRemaining = gameDuration
    }

    private func startTimer() {
        gameTimer?.invalidate()
        gameTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self, self.isPlaying else { return }
            self.timeRemaining = max(0, self.timeRemaining - 0.1)
            if self.timeRemaining <= 0 {
                self.stopGame()
            } else {
                self.maybeSpawnMole()
            }
        }
        if let gameTimer { RunLoop.current.add(gameTimer, forMode: .common) }
    }

    private func maybeSpawnMole() {
        guard isPlaying else { return }
        let now = Date()
        if now.timeIntervalSince(lastSpawnDate) >= nextSpawnDelay {
            spawnMole()
        }
    }

    private func scheduleNextSpawn() {
        lastSpawnDate = .now
        nextSpawnDelay = Double.random(in: spawnIntervalRange)
    }

    private func spawnMole() {
        scheduleNextSpawn()
        let total = rows * columns
        var newIndex: Int
        repeat {
            newIndex = Int.random(in: 0..<total)
        } while newIndex == activeMoleIndex

        activeMoleIndex = newIndex

        moleHideWorkItem?.cancel()
        let hideAfter = Double.random(in: moleUpDurationRange)
        let work = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            self.activeMoleIndex = nil
        }
        moleHideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + hideAfter, execute: work)
    }

    private func whack(index: Int) {
        guard isPlaying, activeMoleIndex == index else { return }
        score += 1
        activeMoleIndex = nil
    }
}

