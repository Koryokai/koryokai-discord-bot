import { ButtonInteraction, DiscordjsError, DiscordjsErrorCodes, LabelBuilder, ModalBuilder, TextInputBuilder, TextInputStyle } from "discord.js";
import { customConsole } from "../common/customConsole";
import { CustomId } from "../enum/customId";
import { setInitialRole } from "../roleEdit/setInitialRole";

export const register = async (interaction: ButtonInteraction): Promise<void> => {

    const fullNameLabel = new LabelBuilder()
        .setLabel("漢字フルネーム")
        .setDescription("※スペースを入れずに入力してください")
        .setTextInputComponent(
            new TextInputBuilder()
                .setCustomId(CustomId.FullNameInput)
                .setRequired(true)
                .setStyle(TextInputStyle.Short)
                .setPlaceholder("横浜太郎")
        );

    const familyNameLabel = new LabelBuilder()
        .setLabel("名字ローマ字")
        .setDescription("※全て半角小文字で入力してください")
        .setTextInputComponent(
            new TextInputBuilder()
                .setCustomId(CustomId.FamilyNameInput)
                .setRequired(true)
                .setStyle(TextInputStyle.Short)
                .setPlaceholder("yokohama")
        );

    const givenNameLabel = new LabelBuilder()
        .setLabel("名前ローマ字")
        .setDescription("※全て半角小文字で入力してください")
        .setTextInputComponent(
            new TextInputBuilder()
                .setCustomId(CustomId.GivenNameInput)
                .setRequired(true)
                .setStyle(TextInputStyle.Short)
                .setPlaceholder("taro")
        );

    const graduatesLabel = new LabelBuilder()
        .setLabel("卒業期")
        .setDescription("※半角数字のみ入力してください")
        .setTextInputComponent(
            new TextInputBuilder()
                .setCustomId(CustomId.GraduatesInput)
                .setRequired(true)
                .setStyle(TextInputStyle.Short)
                .setMaxLength(3) // とりあえず3桁までにしておく
                .setPlaceholder("50")
        );

    const modal = new ModalBuilder()
        .setCustomId(CustomId.RegisterModal+interaction.id)
        .setTitle("お名前 初期設定")
        .addLabelComponents(
            fullNameLabel,
            familyNameLabel,
            givenNameLabel,
            graduatesLabel,
        );
    
    await interaction.showModal(modal);

    try {
        await interaction.awaitModalSubmit({ filter: i => i.customId === CustomId.RegisterModal+interaction.id, time: 180_000 })
            .then(async i => {
                await setInitialRole(i).catch(e => customConsole.error(e));
            });
    } catch (e) {
        // モーダルが未送信のままタイムアウトした場合は正常系として扱う
        if (e instanceof DiscordjsError && e.code === DiscordjsErrorCodes.InteractionCollectorError) {
            customConsole.log("登録モーダルが送信されずにタイムアウトしました");
            return;
        }
        customConsole.error(e);
    }
};
