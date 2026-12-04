# Project Specification: Offline Checkers (Draughts) Mobile App in Flutter

## 1. Overview & Role
Act as a Senior Flutter Game Developer. Build a complete, production-ready, clean-architecture **Offline Checkers (American/English 8x8 Draughts)** mobile application using **Flutter (Dart)**. The app must work 100% offline with zero external network dependencies or intrusive Android permissions, ensuring fast approval on the Google Play Store.

---

## 2. Core Features & Requirements

### A. 8x8 Board & Game Rules Engine
1. **Board Setup:**
   - Standard $8 \times 8$ alternating light and dark square grid (64 squares total).
   - 12 pieces per player placed on the dark squares of the first three rows on opposite sides (e.g., Red/White at the bottom for Player 1, Black/Dark at the top for Player 2 / Bot).
2. **Movement & Capturing Rules:**
   - **Standard Movement:** Regular pieces move diagonally forward by one square onto an unoccupied dark square.
   - **Mandatory Captures (Jumps):** If a capture move is available, the player must take it.
   - **Multi-Jumps (Chain Captures):** If a piece lands on a square after a jump and another capture is immediately available from that new position, the player must continue jumping with the same piece in the same turn.
   - **King Promotion:** When a piece reaches the opponent's back row (row 0 or row 7), it is crowned as a **King**, visually indicated by a distinct **Crown icon** on the piece. Kings can move and capture diagonally both forward and backward.
3. **Visual Highlights & UX:**
   - Tapping a valid piece highlights the selected piece and displays clear **green/yellow dot indicators** on all legal destination squares (valid moves and jump paths).
   - Smooth piece movement animations and clear visual feedback for captured pieces.
   - Game-over detection (when a player loses all pieces or has no legal moves remaining) with a clean Win/Loss/Draw modal dialog and a "Play Again" button.

### B. Game Modes
1. **VS Bot (Single Player AI):**
   - Implement a **Minimax Algorithm with Alpha-Beta Pruning** for the AI opponent.
   - Support three selectable difficulty levels on the Home/Mode selection screen:
     - **Easy:** Depth 1 (with slight randomization for casual play).
     - **Medium:** Depth 3 (balanced tactical play).
     - **Hard:** Depth 5 (strong look-ahead strategy).
   - Add a brief natural delay (e.g., 400–600ms) before the Bot executes its move so the player can clearly follow the board state.
2. **2 Players (Pass & Play):**
   - Local multiplayer mode on a single device where two players take turns moving their pieces.
   - Display a clear turn indicator banner showing whose turn it is (e.g., "Red's Turn" vs. "Black's Turn") and remaining piece counts for both sides.

---

## 3. UI/UX & Design Guidelines
- **Modern, Clean Material 3 Design:** Use a warm wooden or modern slate-and-emerald board theme with high-contrast pieces for readability.
- **Responsive Layout:** The $8 \times 8$ board must scale cleanly across different mobile screen sizes and aspect ratios without overflow.
- **Essential Controls:**
  - Home Screen with Mode Selection (`VS Bot` with Easy/Medium/Hard selector, and `2 Players`).
  - In-game top bar with turn indicator, captured/remaining piece counters, **Restart Game** button, and **Back to Menu** button.
  - Optional toggle for subtle haptic feedback or sound effects (using standard Flutter `HapticFeedback` so no extra asset dependencies break compilation).

---

## 4. Technical Architecture & Deliverables
1. **Clean Separation of Concerns:**
   - `models/`: `Piece`, `Position`, `Move`, `PlayerColor`, `Difficulty`.
   - `logic/`: `CheckersEngine` (pure Dart rule validation, multi-jump handling, win detection) and `MinimaxAI` (Alpha-Beta pruning evaluation function).
   - `providers/` or `controllers/`: State management (using `ChangeNotifier` / `Provider` or clean `StatefulWidget` controller) managing board state, selected piece, valid moves, and AI turn execution.
   - `screens/` & `widgets/`: `HomeScreen`, `GameScreen`, `BoardWidget`, `PieceWidget`.
2. **Code Quality:**
   - Provide complete, runnable, null-safe Dart code with zero placeholders or `// TODO` comments.
   - Include brief inline comments explaining the Minimax evaluation heuristic and multi-jump state transitions.