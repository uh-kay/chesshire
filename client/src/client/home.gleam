import cheg
import client/component
import client/icon
import gleam/option.{type Option, None, Some}
import gleam/uri
import lustre/attribute
import lustre/effect
import lustre/element
import lustre/element/html
import lustre/event
import modem
import shared.{GreatCrossing, TwinPasses}

pub type Model {
  Model(
    game: cheg.Game,
    board_variant: shared.BoardVariant,
    rule_variant: shared.GameVariant,
    current_piece_moves: List(cheg.Move),
    dragged_over_square: Option(Int),
    dragged_piece: Option(component.DraggedPiece),
    current_move: Option(cheg.Move),
    promotion_square: Option(component.PromotionSquare),
    show_promotion: Bool,
    promotion_moves: List(cheg.Move),
  )
}

pub type Message {
  ComponentProducedMessage(component.Message)
  UserClickedCreatePublicGame
  UserClickedFindGame
  UserClickedCreatePrivateGame
  UserClickedReset
  UserClickedBoardVariant(board_variant: shared.BoardVariant)
  UserClickedRuleVariant(rule_variant: shared.GameVariant)
}

pub fn init() -> Model {
  Model(
    game: cheg.new(TwinPasses, shared.FlemishGiant),
    board_variant: TwinPasses,
    rule_variant: shared.FlemishGiant,
    current_piece_moves: [],
    dragged_over_square: None,
    dragged_piece: None,
    current_move: None,
    promotion_square: None,
    show_promotion: False,
    promotion_moves: [],
  )
}

pub fn update(model: Model, message: Message) {
  case message {
    ComponentProducedMessage(component.UserPromotedTo(moves, piece, pos)) ->
      case cheg.promote(moves, piece, pos) {
        Ok(move) -> {
          let game = cheg.apply_move(model.game, move)
          let model =
            Model(
              ..model,
              game:,
              show_promotion: False,
              promotion_moves: [],
              promotion_square: None,
            )

          #(model, effect.none())
        }
        Error(_) -> {
          let model =
            Model(
              ..model,
              show_promotion: False,
              promotion_moves: [],
              promotion_square: None,
            )

          #(model, effect.none())
        }
      }

    ComponentProducedMessage(component.UserClickedPromotionSquare(
      promotion_square,
    )) -> {
      let model =
        Model(
          ..model,
          promotion_square: Some(promotion_square),
          promotion_moves: model.current_piece_moves,
          show_promotion: True,
          current_piece_moves: [],
          dragged_over_square: None,
        )

      #(model, effect.none())
    }

    ComponentProducedMessage(component.UserDraggedToPromotionSquare(
      promotion_square,
    )) -> {
      let model = case model.dragged_piece {
        Some(_) ->
          Model(
            ..model,
            promotion_square: Some(promotion_square),
            dragged_over_square: Some(promotion_square.to),
          )
        None -> model
      }

      #(model, effect.none())
    }

    ComponentProducedMessage(component.UserCancelledPromotion) -> {
      let model = Model(..model, promotion_square: None, show_promotion: False)

      #(model, effect.none())
    }

    ComponentProducedMessage(component.UserDraggedPiece(
      from:,
      pointer_x:,
      pointer_y:,
      offset_x:,
      offset_y:,
      width:,
      height:,
    )) -> {
      let moves = cheg.legal_moves_for_piece(model.game, from)
      let model =
        Model(
          ..model,
          current_piece_moves: moves,
          dragged_piece: Some(component.DraggedPiece(
            width:,
            height:,
            from:,
            pointer_x:,
            pointer_y:,
            offset_x:,
            offset_y:,
          )),
        )

      #(model, effect.none())
    }

    ComponentProducedMessage(component.UserDraggedToTargetSquare(
      move:,
      position:,
    )) -> {
      let model =
        Model(
          ..model,
          current_move: Some(move),
          dragged_over_square: Some(position),
        )

      #(model, effect.none())
    }

    ComponentProducedMessage(component.UserDraggedOutOfTargetSquare) -> {
      let promotion_square = case model.show_promotion {
        True -> model.promotion_square
        False -> None
      }
      let model =
        Model(
          ..model,
          dragged_over_square: None,
          current_move: None,
          promotion_square:,
        )

      #(model, effect.none())
    }

    ComponentProducedMessage(component.UserMovedPiece(pointer_x:, pointer_y:)) -> {
      let model = case model.dragged_piece {
        Some(dragged_piece) -> {
          Model(
            ..model,
            dragged_piece: Some(
              component.DraggedPiece(..dragged_piece, pointer_x:, pointer_y:),
            ),
          )
        }
        None -> model
      }

      #(model, effect.none())
    }

    ComponentProducedMessage(component.UserDroppedPiece) -> {
      let #(show_promotion, promotion_moves) = case
        model.show_promotion,
        model.promotion_square
      {
        True, _ -> #(True, model.promotion_moves)
        False, Some(_) -> #(True, model.current_piece_moves)
        False, None -> #(False, [])
      }
      let game = case model.current_move {
        Some(move) -> cheg.apply_move(model.game, move)
        None -> model.game
      }

      let model =
        Model(
          ..model,
          game:,
          current_piece_moves: [],
          dragged_over_square: None,
          dragged_piece: None,
          current_move: None,
          promotion_moves:,
          show_promotion:,
        )

      #(model, effect.none())
    }

    ComponentProducedMessage(component.UserCancelledDrag) -> {
      let promotion_square = case model.show_promotion {
        True -> model.promotion_square
        False -> None
      }
      let model = Model(..model, dragged_piece: None, promotion_square:)
      #(model, effect.none())
    }

    ComponentProducedMessage(component.UserClickedPiece(piece: _, position:)) -> {
      let moves = cheg.legal_moves_for_piece(model.game, position)
      let model = Model(..model, current_piece_moves: moves)

      #(model, effect.none())
    }

    ComponentProducedMessage(component.UserClickedTargetSquare(move:)) -> {
      let game = cheg.apply_move(model.game, move)
      let model = Model(..model, game:, current_piece_moves: [])

      #(model, effect.none())
    }

    ComponentProducedMessage(component.UserClickedEmptySquare) -> #(
      model,
      effect.none(),
    )

    UserClickedCreatePublicGame -> {
      let effect = case uri.parse("/create") {
        Ok(uri) -> modem.load(uri)
        Error(_) -> effect.none()
      }

      #(model, effect)
    }

    UserClickedFindGame -> {
      let effect = case uri.parse("/game/") {
        Ok(uri) -> modem.load(uri)
        Error(_) -> effect.none()
      }

      #(model, effect)
    }

    UserClickedCreatePrivateGame -> {
      let effect = case uri.parse("/create/private") {
        Ok(uri) -> modem.load(uri)
        Error(_) -> effect.none()
      }

      #(model, effect)
    }

    UserClickedReset -> {
      let model =
        Model(
          ..model,
          game: cheg.new(model.board_variant, model.rule_variant),
          current_piece_moves: [],
        )

      #(model, effect.none())
    }

    UserClickedBoardVariant(board_variant:) -> {
      let model =
        Model(
          ..model,
          game: cheg.new(board_variant, model.rule_variant),
          board_variant:,
        )

      #(model, effect.none())
    }
    UserClickedRuleVariant(rule_variant:) -> {
      let model =
        Model(
          ..model,
          game: cheg.new(model.board_variant, rule_variant),
          rule_variant:,
        )

      #(model, effect.none())
    }
  }
}

pub fn view(model: Model) {
  let small_screen_button_style = attribute.class("w-full justify-center")
  let variant_box_style = [
    attribute.class("flex flex-row md:flex-col mt-2 border-2"),
    attribute.class("border-black rounded-xl truncate w-full"),
    attribute.class("font-comic divide-x-2 dark:divide-dark"),
    attribute.class("md:divide-x-0 md:divide-y-2 divide-black"),
    attribute.class("dark:border-dark"),
  ]

  html.div(
    [
      attribute.class("pt-4 pb-8 md:p-8 px-3 max-w-fit mx-auto"),
      attribute.class("flex flex-col"),
    ],
    [
      html.p([attribute.class("text-3xl font-josefin font-bold")], [
        html.text("Create"),
      ]),

      // Big screen layout
      html.div([attribute.class("mt-2 flex gap-4 pb-8 hidden md:flex")], [
        html.button(
          component.button_style([event.on_click(UserClickedCreatePublicGame)]),
          [icon.plus(), html.text("Public Match")],
        ),
        html.button(
          component.button_style([event.on_click(UserClickedFindGame)]),
          [icon.search(), html.text("Find Match")],
        ),
        html.button(
          component.button_style([event.on_click(UserClickedCreatePrivateGame)]),
          [icon.globe_lock(), html.text("Private Match")],
        ),
      ]),

      // Small screen layout
      html.div([attribute.class("mt-2 gap-4 pb-8 flex flex-col md:hidden")], [
        html.div([attribute.class("flex gap-3")], [
          html.button(
            component.button_style([
              event.on_click(UserClickedCreatePublicGame),
              small_screen_button_style,
            ]),
            [icon.plus(), html.text("Public Match")],
          ),

          html.button(
            component.button_style([
              event.on_click(UserClickedCreatePrivateGame),
              small_screen_button_style,
            ]),
            [icon.globe_lock(), html.text("Private Match")],
          ),
        ]),

        html.button(
          component.button_style([
            event.on_click(UserClickedFindGame),
            small_screen_button_style,
          ]),
          [icon.search(), html.text("Find Match")],
        ),
      ]),

      html.div(
        [
          attribute.class("p-4 md:p-6 border-2 rounded-xl bg-blue-200 md:mt-2"),
          attribute.class("flex flex-col-reverse md:flex-row gap-6"),
          attribute.class("dark:bg-dark-secondary"),
        ],
        [
          html.div([], [
            html.p([attribute.class("text-3xl font-josefin font-bold mb-4")], [
              html.text("Sandbox"),
            ]),
            html.div([attribute.class("flex flex-col gap-4")], [
              html.button(
                component.button_style([
                  event.on_click(UserClickedReset),
                  attribute.class("w-32 justify-center"),
                ]),
                [html.text("Reset")],
              ),
              html.div([], [
                html.label([attribute.class("font-comic text-xl")], [
                  html.text("Board Variant"),
                ]),
                html.div(variant_box_style, [
                  component.variant_button_view(
                    model.board_variant,
                    TwinPasses,
                    UserClickedBoardVariant(shared.TwinPasses),
                    "Twin Passes",
                  ),
                  component.variant_button_view(
                    model.board_variant,
                    GreatCrossing,
                    UserClickedBoardVariant(GreatCrossing),
                    "Great Crossing",
                  ),
                ]),
              ]),
              html.div([], [
                html.label([attribute.class("font-comic text-xl")], [
                  html.text("Rule Variant"),
                ]),
                html.div(variant_box_style, [
                  component.variant_button_view(
                    model.rule_variant,
                    shared.RiverSacrifice,
                    UserClickedRuleVariant(shared.RiverSacrifice),
                    "Classic",
                  ),
                  component.variant_button_view(
                    model.rule_variant,
                    shared.FlemishGiant,
                    UserClickedRuleVariant(shared.FlemishGiant),
                    "Default",
                  ),
                  // component.variant_button_view(
                //   model.rule_variant,
                //   shared.FlemishGiantNoCapture,
                //   UserClickedRuleVariant(shared.FlemishGiantNoCapture),
                //   "No Capture",
                // ),
                ]),
              ]),
            ]),
          ]),

          component.game_view(component.Model(
            game: model.game,
            moves: model.current_piece_moves,
            player_color: Some(shared.White),
            premove: None,
            dragged_over_square: model.dragged_over_square,
            dragged_piece: model.dragged_piece,
            promotion_square: model.promotion_square,
            show_promotion: model.show_promotion,
            promotion_moves: model.promotion_moves,
          ))
            |> element.map(ComponentProducedMessage),
        ],
      ),

      component.dragged_piece_view(model.game, model.dragged_piece)
        |> element.map(ComponentProducedMessage),
    ],
  )
  |> component.game_layout(model.dragged_piece, ComponentProducedMessage)
}
